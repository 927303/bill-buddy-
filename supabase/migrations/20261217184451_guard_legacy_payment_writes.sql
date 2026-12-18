-- Guard legacy browser writes as well as the new RPC endpoints.
BEGIN;

CREATE OR REPLACE FUNCTION public.guard_bill_payment_insert()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO ''
AS $function$
DECLARE
  v_due date;
BEGIN
  IF auth.uid() IS NULL OR NEW.user_id IS DISTINCT FROM auth.uid() THEN
    RAISE EXCEPTION 'Invalid bill payment owner';
  END IF;
  IF NOT public.is_active(NEW.user_id) THEN
    RAISE EXCEPTION 'Active trial or Premium required';
  END IF;

  SELECT due_date INTO v_due
  FROM public.bills
  WHERE id = NEW.bill_id AND user_id = NEW.user_id
  FOR UPDATE;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Bill not found';
  END IF;

  NEW.bill_due_date := v_due;
  RETURN NEW;
END;
$function$;

DROP TRIGGER IF EXISTS guard_bill_payment_insert ON public.bill_payments;
CREATE TRIGGER guard_bill_payment_insert
BEFORE INSERT ON public.bill_payments
FOR EACH ROW EXECUTE FUNCTION public.guard_bill_payment_insert();

CREATE OR REPLACE FUNCTION public.guard_udhar_payment_insert()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO ''
AS $function$
DECLARE
  v_total numeric;
  v_paid numeric;
BEGIN
  IF auth.uid() IS NULL OR NEW.user_id IS DISTINCT FROM auth.uid() THEN
    RAISE EXCEPTION 'Invalid repayment owner';
  END IF;
  IF NOT public.is_active(NEW.user_id) THEN
    RAISE EXCEPTION 'Active trial or Premium required';
  END IF;
  IF NEW.amount IS NULL OR NEW.amount <= 0 THEN
    RAISE EXCEPTION 'Enter a valid repayment amount';
  END IF;

  SELECT amount INTO v_total
  FROM public.udhar
  WHERE id = NEW.udhar_id AND user_id = NEW.user_id
  FOR UPDATE;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Udhar record not found';
  END IF;

  SELECT coalesce(sum(amount),0) INTO v_paid
  FROM public.udhar_payments
  WHERE udhar_id = NEW.udhar_id AND user_id = NEW.user_id;

  IF NEW.amount > v_total - v_paid THEN
    RAISE EXCEPTION 'Repayment exceeds remaining balance';
  END IF;

  RETURN NEW;
END;
$function$;

DROP TRIGGER IF EXISTS guard_udhar_payment_insert ON public.udhar_payments;
CREATE TRIGGER guard_udhar_payment_insert
BEFORE INSERT ON public.udhar_payments
FOR EACH ROW EXECUTE FUNCTION public.guard_udhar_payment_insert();

COMMIT;
