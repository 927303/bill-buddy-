-- Prevent duplicate clicks from marking the next recurring bill cycle paid.
-- The caller must submit the due date it saw when the action was initiated.
BEGIN;

DROP FUNCTION IF EXISTS public.mark_bill_paid(uuid);

CREATE OR REPLACE FUNCTION public.mark_bill_paid(
  p_bill_id uuid,
  p_expected_due_date date DEFAULT NULL
)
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
  IF p_expected_due_date IS NULL THEN
    RAISE EXCEPTION 'Refresh Bill Buddy before marking a bill paid';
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

  -- A second click carries the old due date. After the first transaction
  -- advances the recurring bill, the second transaction safely exits here.
  IF v_bill.due_date IS DISTINCT FROM p_expected_due_date THEN
    RETURN 'already_recorded';
  END IF;

  IF EXISTS (
    SELECT 1 FROM public.bill_payments
    WHERE bill_id = v_bill.id AND bill_due_date = p_expected_due_date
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
    UPDATE public.bills
    SET done = true
    WHERE id = v_bill.id AND user_id = auth.uid()
      AND due_date = p_expected_due_date;
  ELSE
    UPDATE public.bills
    SET due_date = v_next_due
    WHERE id = v_bill.id AND user_id = auth.uid()
      AND due_date = p_expected_due_date;
  END IF;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Bill cycle changed before payment could be saved';
  END IF;

  RETURN 'paid';
END;
$function$;

REVOKE ALL ON FUNCTION public.mark_bill_paid(uuid, date) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.mark_bill_paid(uuid, date) TO authenticated;

COMMIT;
