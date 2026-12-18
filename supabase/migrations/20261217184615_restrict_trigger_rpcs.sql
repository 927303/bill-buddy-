-- Tighten RPC exposure for trigger-only functions and remove arbitrary-user active-status RPC.
BEGIN;

CREATE OR REPLACE FUNCTION public.user_is_active()
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY INVOKER
SET search_path TO ''
AS $function$
  SELECT auth.uid() IS NOT NULL AND EXISTS (
    SELECT 1 FROM public.profiles
    WHERE id = auth.uid()
      AND coalesce(suspended,false) = false
      AND (trial_ends_at > now() OR premium_until > now())
  );
$function$;

REVOKE ALL ON FUNCTION public.user_is_active() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.user_is_active() TO authenticated;

-- This parameterized helper is only needed internally by trusted definer routines.
REVOKE ALL ON FUNCTION public.is_active(uuid) FROM PUBLIC, anon, authenticated;

-- Trigger-only routines must not be callable through the public RPC API.
REVOKE ALL ON FUNCTION public.guard_bill_payment_insert() FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.guard_udhar_payment_insert() FROM PUBLIC, anon, authenticated;

ALTER POLICY bill_payments_ins ON public.bill_payments
  WITH CHECK (user_id = (SELECT auth.uid()) AND (SELECT public.user_is_active()));
ALTER POLICY bill_payments_upd ON public.bill_payments
  USING (user_id = (SELECT auth.uid()) AND (SELECT public.user_is_active()))
  WITH CHECK (user_id = (SELECT auth.uid()) AND (SELECT public.user_is_active()));

ALTER POLICY bills_ins ON public.bills
  WITH CHECK (user_id = (SELECT auth.uid()) AND (SELECT public.user_is_active()));
ALTER POLICY bills_upd ON public.bills
  USING (user_id = (SELECT auth.uid()) AND (SELECT public.user_is_active()))
  WITH CHECK (user_id = (SELECT auth.uid()) AND (SELECT public.user_is_active()));

ALTER POLICY expenses_ins ON public.expenses
  WITH CHECK (user_id = (SELECT auth.uid()) AND (SELECT public.user_is_active()));
ALTER POLICY expenses_upd ON public.expenses
  USING (user_id = (SELECT auth.uid()) AND (SELECT public.user_is_active()))
  WITH CHECK (user_id = (SELECT auth.uid()) AND (SELECT public.user_is_active()));

ALTER POLICY udhar_ins ON public.udhar
  WITH CHECK (user_id = (SELECT auth.uid()) AND (SELECT public.user_is_active()));
ALTER POLICY udhar_upd ON public.udhar
  USING (user_id = (SELECT auth.uid()) AND (SELECT public.user_is_active()))
  WITH CHECK (user_id = (SELECT auth.uid()) AND (SELECT public.user_is_active()));

ALTER POLICY udhar_payments_ins ON public.udhar_payments
  WITH CHECK (user_id = (SELECT auth.uid()) AND (SELECT public.user_is_active()));
ALTER POLICY udhar_payments_upd ON public.udhar_payments
  USING (user_id = (SELECT auth.uid()) AND (SELECT public.user_is_active()))
  WITH CHECK (user_id = (SELECT auth.uid()) AND (SELECT public.user_is_active()));

COMMIT;
