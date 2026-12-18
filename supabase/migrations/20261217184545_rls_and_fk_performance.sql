-- Bill Buddy FK indexes and RLS initplan optimizations.
BEGIN;

CREATE INDEX IF NOT EXISTS bill_payments_user_id_idx ON public.bill_payments(user_id);
CREATE INDEX IF NOT EXISTS bills_user_id_idx ON public.bills(user_id);
CREATE INDEX IF NOT EXISTS expenses_user_id_idx ON public.expenses(user_id);
CREATE INDEX IF NOT EXISTS payment_requests_plan_id_idx ON public.payment_requests(plan_id);
CREATE INDEX IF NOT EXISTS payment_requests_user_id_idx ON public.payment_requests(user_id);
CREATE INDEX IF NOT EXISTS udhar_user_id_idx ON public.udhar(user_id);
CREATE INDEX IF NOT EXISTS udhar_payments_udhar_id_idx ON public.udhar_payments(udhar_id);
CREATE INDEX IF NOT EXISTS udhar_payments_user_id_idx ON public.udhar_payments(user_id);

ALTER POLICY bill_payments_del ON public.bill_payments
  USING (user_id = (SELECT auth.uid()));
ALTER POLICY bill_payments_ins ON public.bill_payments
  WITH CHECK (user_id = (SELECT auth.uid()) AND (SELECT public.is_active((SELECT auth.uid()))));
ALTER POLICY bill_payments_sel ON public.bill_payments
  USING (user_id = (SELECT auth.uid()));
ALTER POLICY bill_payments_upd ON public.bill_payments
  USING (user_id = (SELECT auth.uid()) AND (SELECT public.is_active((SELECT auth.uid()))))
  WITH CHECK (user_id = (SELECT auth.uid()) AND (SELECT public.is_active((SELECT auth.uid()))));

ALTER POLICY bills_del ON public.bills
  USING (user_id = (SELECT auth.uid()));
ALTER POLICY bills_ins ON public.bills
  WITH CHECK (user_id = (SELECT auth.uid()) AND (SELECT public.is_active((SELECT auth.uid()))));
ALTER POLICY bills_sel ON public.bills
  USING (user_id = (SELECT auth.uid()));
ALTER POLICY bills_upd ON public.bills
  USING (user_id = (SELECT auth.uid()) AND (SELECT public.is_active((SELECT auth.uid()))))
  WITH CHECK (user_id = (SELECT auth.uid()) AND (SELECT public.is_active((SELECT auth.uid()))));

ALTER POLICY expenses_del ON public.expenses
  USING (user_id = (SELECT auth.uid()));
ALTER POLICY expenses_ins ON public.expenses
  WITH CHECK (user_id = (SELECT auth.uid()) AND (SELECT public.is_active((SELECT auth.uid()))));
ALTER POLICY expenses_sel ON public.expenses
  USING (user_id = (SELECT auth.uid()));
ALTER POLICY expenses_upd ON public.expenses
  USING (user_id = (SELECT auth.uid()) AND (SELECT public.is_active((SELECT auth.uid()))))
  WITH CHECK (user_id = (SELECT auth.uid()) AND (SELECT public.is_active((SELECT auth.uid()))));

ALTER POLICY p_sel ON public.profiles
  USING (id = (SELECT auth.uid()));
ALTER POLICY p_upd ON public.profiles
  USING (id = (SELECT auth.uid()))
  WITH CHECK (id = (SELECT auth.uid()));

ALTER POLICY rf_sel ON public.referrals
  USING (referrer = (SELECT auth.uid()) OR referred = (SELECT auth.uid()));

ALTER POLICY udhar_del ON public.udhar
  USING (user_id = (SELECT auth.uid()));
ALTER POLICY udhar_ins ON public.udhar
  WITH CHECK (user_id = (SELECT auth.uid()) AND (SELECT public.is_active((SELECT auth.uid()))));
ALTER POLICY udhar_sel ON public.udhar
  USING (user_id = (SELECT auth.uid()));
ALTER POLICY udhar_upd ON public.udhar
  USING (user_id = (SELECT auth.uid()) AND (SELECT public.is_active((SELECT auth.uid()))))
  WITH CHECK (user_id = (SELECT auth.uid()) AND (SELECT public.is_active((SELECT auth.uid()))));

ALTER POLICY udhar_payments_del ON public.udhar_payments
  USING (user_id = (SELECT auth.uid()));
ALTER POLICY udhar_payments_ins ON public.udhar_payments
  WITH CHECK (user_id = (SELECT auth.uid()) AND (SELECT public.is_active((SELECT auth.uid()))));
ALTER POLICY udhar_payments_sel ON public.udhar_payments
  USING (user_id = (SELECT auth.uid()));
ALTER POLICY udhar_payments_upd ON public.udhar_payments
  USING (user_id = (SELECT auth.uid()) AND (SELECT public.is_active((SELECT auth.uid()))))
  WITH CHECK (user_id = (SELECT auth.uid()) AND (SELECT public.is_active((SELECT auth.uid()))));

COMMIT;
