-- Rollback for guard_legacy_payment_writes.
BEGIN;
DROP TRIGGER IF EXISTS guard_bill_payment_insert ON public.bill_payments;
DROP FUNCTION IF EXISTS public.guard_bill_payment_insert();
DROP TRIGGER IF EXISTS guard_udhar_payment_insert ON public.udhar_payments;
DROP FUNCTION IF EXISTS public.guard_udhar_payment_insert();
COMMIT;
