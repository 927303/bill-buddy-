-- Safe rollback: do not restore the unsafe one-argument payment RPC.
-- Older cached clients receive a clear refresh error instead of advancing a cycle.
BEGIN;

DROP FUNCTION IF EXISTS public.mark_bill_paid(uuid, date);

CREATE OR REPLACE FUNCTION public.mark_bill_paid(p_bill_id uuid)
RETURNS text
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO ''
AS $function$
BEGIN
  RAISE EXCEPTION 'Bill Buddy update required: refresh the app before marking bills paid';
END;
$function$;

REVOKE ALL ON FUNCTION public.mark_bill_paid(uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.mark_bill_paid(uuid) TO authenticated;

COMMIT;
