-- Rollback for restrict_trigger_rpcs.
-- Keep trigger-only RPC revocations in place as a security hardening measure.
BEGIN;

ALTER POLICY bill_payments_ins ON public.bill_payments
  WITH CHECK (user_id = (SELECT auth.uid()) AND (SELECT public.is_active((SELECT auth.uid()))));
ALTER POLICY bill_payments_upd ON public.bill_payments
  USING (user_id = (SELECT auth.uid()) AND (SELECT public.is_active((SELECT auth.uid()))))
  WITH CHECK (user_id = (SELECT auth.uid()) AND (SELECT public.is_active((SELECT auth.uid()))));

ALTER POLICY bills_ins ON public.bills
  WITH CHECK (user_id = (SELECT auth.uid()) AND (SELECT public.is_active((SELECT auth.uid()))));
ALTER POLICY bills_upd ON public.bills
  USING (user_id = (SELECT auth.uid()) AND (SELECT public.is_active((SELECT auth.uid()))))
  WITH CHECK (user_id = (SELECT auth.uid()) AND (SELECT public.is_active((SELECT auth.uid()))));

ALTER POLICY expenses_ins ON public.expenses
  WITH CHECK (user_id = (SELECT auth.uid()) AND (SELECT public.is_active((SELECT auth.uid()))));
ALTER POLICY expenses_upd ON public.expenses
  USING (user_id = (SELECT auth.uid()) AND (SELECT public.is_active((SELECT auth.uid()))))
  WITH CHECK (user_id = (SELECT auth.uid()) AND (SELECT public.is_active((SELECT auth.uid()))));

ALTER POLICY udhar_ins ON public.udhar
  WITH CHECK (user_id = (SELECT auth.uid()) AND (SELECT public.is_active((SELECT auth.uid()))));
ALTER POLICY udhar_upd ON public.udhar
  USING (user_id = (SELECT auth.uid()) AND (SELECT public.is_active((SELECT auth.uid()))))
  WITH CHECK (user_id = (SELECT auth.uid()) AND (SELECT public.is_active((SELECT auth.uid()))));

ALTER POLICY udhar_payments_ins ON public.udhar_payments
  WITH CHECK (user_id = (SELECT auth.uid()) AND (SELECT public.is_active((SELECT auth.uid()))));
ALTER POLICY udhar_payments_upd ON public.udhar_payments
  USING (user_id = (SELECT auth.uid()) AND (SELECT public.is_active((SELECT auth.uid()))))
  WITH CHECK (user_id = (SELECT auth.uid()) AND (SELECT public.is_active((SELECT auth.uid()))));

GRANT EXECUTE ON FUNCTION public.is_active(uuid) TO authenticated;
DROP FUNCTION IF EXISTS public.user_is_active();

COMMIT;
