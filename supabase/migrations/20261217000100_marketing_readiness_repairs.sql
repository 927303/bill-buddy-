-- Bill Buddy reliability and marketing-readiness repair migration
-- Prepared against the live schema snapshot on 2026-12-17.
-- Apply only after reviewing this migration and taking a database backup.

BEGIN;

-- 1) Make bill payment history idempotent per bill due-cycle.
ALTER TABLE public.bill_payments
  ADD COLUMN IF NOT EXISTS bill_due_date date;

CREATE UNIQUE INDEX IF NOT EXISTS bill_payments_one_per_bill_cycle
  ON public.bill_payments (bill_id, bill_due_date)
  WHERE bill_id IS NOT NULL AND bill_due_date IS NOT NULL;

CREATE OR REPLACE FUNCTION public.mark_bill_paid(p_bill_id uuid)
RETURNS text
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO ''
AS $function$
DECLARE
  v_bill public.bills;
  v_next_due date;
  v_repeat text;
BEGIN
  IF auth.uid() IS NULL THEN
    RAISE EXCEPTION 'Authentication required';
  END IF;
  IF NOT public.is_active(auth.uid()) THEN
    RAISE EXCEPTION 'Active trial or Premium required';
  END IF;

  SELECT * INTO v_bill
  FROM public.bills
  WHERE id = p_bill_id AND user_id = auth.uid()
  FOR UPDATE;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Bill not found';
  END IF;

  IF EXISTS (
    SELECT 1 FROM public.bill_payments
    WHERE bill_id = v_bill.id AND bill_due_date = v_bill.due_date
  ) THEN
    RETURN 'already_recorded';
  END IF;

  v_repeat := lower(coalesce(v_bill.repeat, 'once'));
  CASE v_repeat
    WHEN 'once', '1', 'one-time', 'one_time' THEN
      v_next_due := NULL;
    WHEN 'weekly' THEN
      v_next_due := v_bill.due_date + 7;
    WHEN 'monthly' THEN
      v_next_due := (v_bill.due_date + interval '1 month')::date;
    WHEN 'quarterly' THEN
      v_next_due := (v_bill.due_date + interval '3 months')::date;
    WHEN 'yearly' THEN
      v_next_due := (v_bill.due_date + interval '12 months')::date;
    ELSE
      RAISE EXCEPTION 'Unsupported bill repeat interval: %', v_repeat;
  END CASE;

  INSERT INTO public.bill_payments
    (bill_id, user_id, paid_on, amount, name, bill_due_date)
  VALUES
    (v_bill.id, auth.uid(), current_date, v_bill.amount, v_bill.name, v_bill.due_date)
  ON CONFLICT (bill_id, bill_due_date)
    WHERE bill_id IS NOT NULL AND bill_due_date IS NOT NULL
    DO NOTHING;

  IF v_next_due IS NULL THEN
    UPDATE public.bills SET done = true WHERE id = v_bill.id AND user_id = auth.uid();
  ELSE
    UPDATE public.bills SET due_date = v_next_due WHERE id = v_bill.id AND user_id = auth.uid();
  END IF;

  RETURN 'paid';
END;
$function$;

REVOKE ALL ON FUNCTION public.mark_bill_paid(uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.mark_bill_paid(uuid) TO authenticated;

-- 2) Serialize admin decisions so one pending request cannot activate twice.
CREATE OR REPLACE FUNCTION public.admin_decide_payment(rid uuid, ok boolean)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO ''
AS $function$
DECLARE
  r public.payment_requests;
  v_months integer;
BEGIN
  IF auth.uid() IS NULL OR NOT public.is_admin() THEN
    RAISE EXCEPTION 'Not allowed';
  END IF;

  SELECT * INTO r
  FROM public.payment_requests
  WHERE id = rid
  FOR UPDATE;

  IF NOT FOUND OR r.status <> 'pending' THEN
    RAISE EXCEPTION 'Not pending';
  END IF;

  IF ok THEN
    SELECT months INTO v_months
    FROM public.plans
    WHERE id = r.plan_id;

    IF v_months IS NULL OR v_months < 1 THEN
      RAISE EXCEPTION 'Invalid subscription plan';
    END IF;

    PERFORM public.add_months_to(r.user_id, v_months);
  END IF;

  UPDATE public.payment_requests
  SET status = CASE WHEN ok THEN 'approved' ELSE 'rejected' END,
      decided_by = auth.uid(),
      decided_at = now()
  WHERE id = rid AND status = 'pending';

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Payment request decision was not saved';
  END IF;
END;
$function$;

REVOKE ALL ON FUNCTION public.admin_decide_payment(uuid, boolean) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.admin_decide_payment(uuid, boolean) TO authenticated;

-- 3) Validate Udhar repayments inside the database and serialize concurrent repayments.
CREATE OR REPLACE FUNCTION public.record_udhar_payment(
  p_udhar_id uuid,
  p_amount numeric,
  p_paid_on date DEFAULT current_date
)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO ''
AS $function$
DECLARE
  v_total numeric;
  v_paid numeric;
BEGIN
  IF auth.uid() IS NULL THEN
    RAISE EXCEPTION 'Authentication required';
  END IF;
  IF NOT public.is_active(auth.uid()) THEN
    RAISE EXCEPTION 'Active trial or Premium required';
  END IF;
  IF p_amount IS NULL OR p_amount <= 0 THEN
    RAISE EXCEPTION 'Enter a valid repayment amount';
  END IF;

  SELECT amount INTO v_total
  FROM public.udhar
  WHERE id = p_udhar_id AND user_id = auth.uid()
  FOR UPDATE;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Udhar record not found';
  END IF;

  SELECT coalesce(sum(amount), 0) INTO v_paid
  FROM public.udhar_payments
  WHERE udhar_id = p_udhar_id AND user_id = auth.uid();

  IF p_amount > v_total - v_paid THEN
    RAISE EXCEPTION 'Repayment exceeds remaining balance';
  END IF;

  INSERT INTO public.udhar_payments (udhar_id, user_id, amount, paid_on)
  VALUES (p_udhar_id, auth.uid(), p_amount, coalesce(p_paid_on, current_date));
END;
$function$;

REVOKE ALL ON FUNCTION public.record_udhar_payment(uuid, numeric, date) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.record_udhar_payment(uuid, numeric, date) TO authenticated;

-- 4) Fix referral claim result: do not report success when an insert was ignored.
CREATE OR REPLACE FUNCTION public.claim_referral(c text)
RETURNS text
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO ''
AS $function$
DECLARE
  me public.profiles;
  r uuid;
  v_rows integer;
BEGIN
  IF auth.uid() IS NULL THEN
    RAISE EXCEPTION 'Authentication required';
  END IF;

  SELECT * INTO me
  FROM public.profiles
  WHERE id = auth.uid()
  FOR UPDATE;

  IF NOT FOUND THEN
    RETURN 'profile_missing';
  END IF;
  IF me.referred_by IS NOT NULL THEN
    RETURN 'already_claimed';
  END IF;

  SELECT id INTO r
  FROM public.profiles
  WHERE referral_code = pg_catalog.upper(pg_catalog.trim(c));

  IF r IS NULL OR r = me.id THEN
    RETURN 'invalid';
  END IF;
  IF me.created_at < pg_catalog.now() - interval '2 days'
     OR EXISTS (SELECT 1 FROM public.bills WHERE user_id = me.id) THEN
    RETURN 'not_new';
  END IF;

  INSERT INTO public.referrals(referrer, referred)
  VALUES (r, me.id)
  ON CONFLICT DO NOTHING;

  GET DIAGNOSTICS v_rows = ROW_COUNT;
  IF v_rows = 0 THEN
    RETURN 'already_claimed';
  END IF;

  UPDATE public.profiles SET referred_by = r
  WHERE id = me.id AND referred_by IS NULL;

  RETURN 'ok';
END;
$function$;

REVOKE ALL ON FUNCTION public.claim_referral(text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.claim_referral(text) TO authenticated;

-- 5) Serialize first-bill reward and referral-cap checks.
CREATE OR REPLACE FUNCTION public.on_first_bill()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO ''
AS $function$
DECLARE
  rf public.referrals;
  cap integer;
  v_count integer;
BEGIN
  -- Lock the referred profile first so concurrent first-bill inserts serialize.
  PERFORM 1 FROM public.profiles WHERE id = NEW.user_id FOR UPDATE;

  SELECT count(*) INTO v_count
  FROM public.bills
  WHERE user_id = NEW.user_id;

  IF v_count > 1 THEN
    RETURN NEW;
  END IF;

  SELECT * INTO rf
  FROM public.referrals
  WHERE referred = NEW.user_id AND status = 'pending'
  FOR UPDATE;

  IF NOT FOUND THEN
    RETURN NEW;
  END IF;

  -- Lock the referrer profile to serialize cap checks across different referrals.
  PERFORM 1 FROM public.profiles WHERE id = rf.referrer FOR UPDATE;

  SELECT coalesce(max(value::integer), 10) INTO cap
  FROM public.app_settings
  WHERE key = 'referral_cap';
  cap := greatest(coalesce(cap, 10), 0);

  SELECT count(*) INTO v_count
  FROM public.referrals
  WHERE referrer = rf.referrer AND status = 'rewarded';

  IF v_count >= cap THEN
    UPDATE public.referrals
    SET status = 'capped', first_bill_at = pg_catalog.now()
    WHERE id = rf.id AND status = 'pending';
  ELSE
    PERFORM public.add_months_to(rf.referrer, 1);
    PERFORM public.add_months_to(NEW.user_id, 1);
    UPDATE public.referrals
    SET status = 'rewarded', first_bill_at = pg_catalog.now()
    WHERE id = rf.id AND status = 'pending';
  END IF;

  RETURN NEW;
END;
$function$;

-- 6) Ensure payment requests reference the active plans table, not the legacy table.
ALTER TABLE public.payment_requests
  ALTER COLUMN plan_id SET NOT NULL;
ALTER TABLE public.payment_requests
  DROP CONSTRAINT IF EXISTS payment_requests_months_fkey;
ALTER TABLE public.payment_requests
  ADD CONSTRAINT payment_requests_plan_id_fkey
  FOREIGN KEY (plan_id) REFERENCES public.plans(id);

-- 7) Admin-only endpoint for listing screenshot paths; actual files remain private.
CREATE OR REPLACE FUNCTION public.admin_payment_screenshots()
RETURNS TABLE(request_id uuid, screenshot_path text)
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO ''
AS $function$
BEGIN
  IF auth.uid() IS NULL OR NOT public.is_admin() THEN
    RAISE EXCEPTION 'Not allowed';
  END IF;

  RETURN QUERY
  SELECT r.id, r.screenshot_path
  FROM public.payment_requests r
  WHERE r.screenshot_path IS NOT NULL
  ORDER BY r.created_at DESC
  LIMIT 500;
END;
$function$;

REVOKE ALL ON FUNCTION public.admin_payment_screenshots() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.admin_payment_screenshots() TO authenticated;

COMMIT;
