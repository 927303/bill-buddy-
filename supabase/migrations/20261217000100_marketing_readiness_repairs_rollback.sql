-- Bill Buddy marketing-readiness repair rollback.
-- Run only if the repair migration must be reverted.
BEGIN;

DROP FUNCTION IF EXISTS public.mark_bill_paid(uuid);
DROP FUNCTION IF EXISTS public.record_udhar_payment(uuid, numeric, date);
DROP FUNCTION IF EXISTS public.admin_payment_screenshots();

CREATE OR REPLACE FUNCTION public.admin_decide_payment(rid uuid, ok boolean)
RETURNS void LANGUAGE plpgsql SECURITY DEFINER SET search_path TO ''
AS $function$
DECLARE
  r public.payment_requests;
BEGIN
  IF NOT public.is_admin() THEN
    RAISE EXCEPTION 'Not allowed';
  END IF;
  SELECT * INTO r FROM public.payment_requests
  WHERE id = rid AND status = 'pending';
  IF NOT FOUND THEN RAISE EXCEPTION 'Not pending'; END IF;
  IF ok THEN
    PERFORM public.add_months_to(r.user_id,
      (SELECT months FROM public.plans WHERE id = r.plan_id));
  END IF;
  UPDATE public.payment_requests
  SET status = CASE WHEN ok THEN 'approved' ELSE 'rejected' END,
      decided_by = auth.uid(), decided_at = now()
  WHERE id = rid;
END;
$function$;

CREATE OR REPLACE FUNCTION public.claim_referral(c text)
RETURNS text LANGUAGE plpgsql SECURITY DEFINER SET search_path TO ''
AS $function$
DECLARE
  r uuid;
  me public.profiles;
BEGIN
  SELECT * INTO me FROM public.profiles WHERE id = auth.uid();
  SELECT id INTO r FROM public.profiles WHERE referral_code = pg_catalog.upper(c);
  IF r IS NULL OR r = me.id THEN RETURN 'invalid'; END IF;
  IF me.created_at < pg_catalog.now() - interval '2 days'
     OR EXISTS (SELECT 1 FROM public.bills WHERE user_id = me.id) THEN
    RETURN 'not_new';
  END IF;
  INSERT INTO public.referrals(referrer, referred)
  VALUES (r, me.id) ON CONFLICT DO NOTHING;
  UPDATE public.profiles SET referred_by = r
  WHERE id = me.id AND referred_by IS NULL;
  RETURN 'ok';
END;
$function$;

CREATE OR REPLACE FUNCTION public.on_first_bill()
RETURNS trigger LANGUAGE plpgsql SECURITY DEFINER SET search_path TO ''
AS $function$
DECLARE
  rf public.referrals;
  cap integer;
BEGIN
  IF (SELECT count(*) FROM public.bills WHERE user_id = NEW.user_id) > 1 THEN
    RETURN NEW;
  END IF;
  SELECT * INTO rf FROM public.referrals
  WHERE referred = NEW.user_id AND status = 'pending';
  IF FOUND THEN
    SELECT value::integer INTO cap FROM public.app_settings WHERE key = 'referral_cap';
    IF (SELECT count(*) FROM public.referrals
        WHERE referrer = rf.referrer AND status = 'rewarded') >= cap THEN
      UPDATE public.referrals SET status = 'capped',
        first_bill_at = pg_catalog.now() WHERE id = rf.id;
    ELSE
      PERFORM public.add_months_to(rf.referrer, 1);
      PERFORM public.add_months_to(NEW.user_id, 1);
      UPDATE public.referrals SET status = 'rewarded',
        first_bill_at = pg_catalog.now() WHERE id = rf.id;
    END IF;
  END IF;
  RETURN NEW;
END;
$function$;

ALTER TABLE public.payment_requests
  DROP CONSTRAINT IF EXISTS payment_requests_plan_id_fkey;
ALTER TABLE public.payment_requests
  ADD CONSTRAINT payment_requests_months_fkey
  FOREIGN KEY (months) REFERENCES public.plans_old_261206153838(months);

DROP INDEX IF EXISTS public.bill_payments_one_per_bill_cycle;
ALTER TABLE public.bill_payments DROP COLUMN IF EXISTS bill_due_date;

COMMIT;
