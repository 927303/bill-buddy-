-- Rollback for rls_and_fk_performance.
BEGIN;

ALTER POLICY bill_payments_del ON public.bill_payments USING (user_id = auth.uid());
ALTER POLICY bill_payments_ins ON public.bill_payments WITH CHECK ((user_id = auth.uid()) AND is_active(auth.uid()));
ALTER POLICY bill_payments_sel ON public.bill_payments USING (user_id = auth.uid());
ALTER POLICY bill_payments_upd ON public.bill_payments USING ((user_id = auth.uid()) AND is_active(auth.uid()));

ALTER POLICY bills_del ON public.bills USING (user_id = auth.uid());
ALTER POLICY bills_ins ON public.bills WITH CHECK ((user_id = auth.uid()) AND is_active(auth.uid()));
ALTER POLICY bills_sel ON public.bills USING (user_id = auth.uid());
ALTER POLICY bills_upd ON public.bills USING ((user_id = auth.uid()) AND is_active(auth.uid()));

ALTER POLICY expenses_del ON public.expenses USING (user_id = auth.uid());
ALTER POLICY expenses_ins ON public.expenses WITH CHECK ((user_id = auth.uid()) AND is_active(auth.uid()));
ALTER POLICY expenses_sel ON public.expenses USING (user_id = auth.uid());
ALTER POLICY expenses_upd ON public.expenses USING ((user_id = auth.uid()) AND is_active(auth.uid()));

ALTER POLICY p_sel ON public.profiles USING (id = auth.uid());
ALTER POLICY p_upd ON public.profiles USING (id = auth.uid());
ALTER POLICY rf_sel ON public.referrals USING ((referrer = auth.uid()) OR (referred = auth.uid()));

ALTER POLICY udhar_del ON public.udhar USING (user_id = auth.uid());
ALTER POLICY udhar_ins ON public.udhar WITH CHECK ((user_id = auth.uid()) AND is_active(auth.uid()));
ALTER POLICY udhar_sel ON public.udhar USING (user_id = auth.uid());
ALTER POLICY udhar_upd ON public.udhar USING ((user_id = auth.uid()) AND is_active(auth.uid()));

ALTER POLICY udhar_payments_del ON public.udhar_payments USING (user_id = auth.uid());
ALTER POLICY udhar_payments_ins ON public.udhar_payments WITH CHECK ((user_id = auth.uid()) AND is_active(auth.uid()));
ALTER POLICY udhar_payments_sel ON public.udhar_payments USING (user_id = auth.uid());
ALTER POLICY udhar_payments_upd ON public.udhar_payments USING ((user_id = auth.uid()) AND is_active(auth.uid()));

DROP INDEX IF EXISTS public.bill_payments_user_id_idx;
DROP INDEX IF EXISTS public.bills_user_id_idx;
DROP INDEX IF EXISTS public.expenses_user_id_idx;
DROP INDEX IF EXISTS public.payment_requests_plan_id_idx;
DROP INDEX IF EXISTS public.payment_requests_user_id_idx;
DROP INDEX IF EXISTS public.udhar_user_id_idx;
DROP INDEX IF EXISTS public.udhar_payments_udhar_id_idx;
DROP INDEX IF EXISTS public.udhar_payments_user_id_idx;

COMMIT;
