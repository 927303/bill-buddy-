-- Serialize payment-request creation per user and reject missing auth context.
-- This closes the race where simultaneous requests could exceed the pending cap.
BEGIN;

CREATE OR REPLACE FUNCTION public.create_payment_request(p text, u text)
RETURNS text
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO ''
AS $function$
DECLARE
  pr public.plans;
  c text;
  v_user uuid;
  v_pending integer;
BEGIN
  v_user := auth.uid();
  IF v_user IS NULL THEN
    RAISE EXCEPTION 'Authentication required';
  END IF;

  -- Serialize requests for this account before checking the pending limit.
  SELECT id INTO v_user
  FROM public.profiles
  WHERE id = v_user
  FOR UPDATE;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Profile not found';
  END IF;

  u := upper(trim(u));
  IF u IS NULL OR u !~ '^[A-Z0-9]{8,30}$' THEN
    RAISE EXCEPTION 'Invalid UTR';
  END IF;

  SELECT count(*) INTO v_pending
  FROM public.payment_requests
  WHERE user_id = auth.uid()
    AND status = 'pending';

  IF v_pending >= 3 THEN
    RAISE EXCEPTION 'Max 3 pending requests';
  END IF;

  SELECT * INTO pr
  FROM public.plans
  WHERE id = p;

  IF NOT FOUND OR pr.months IS NULL OR pr.months < 1 OR pr.price IS NULL OR pr.price < 1 THEN
    RAISE EXCEPTION 'Bad plan';
  END IF;

  c := 'BB-' || to_char(now(), 'DDMMYY') ||
       '-' || upper(substr(md5(random()::text), 1, 6));

  INSERT INTO public.payment_requests (
    request_code, months, amount_inr, code, user_id, plan_id, amount, utr
  )
  VALUES (
    c, pr.months, pr.price, c, auth.uid(), p, pr.price, u
  );

  RETURN c;

EXCEPTION
  WHEN unique_violation THEN
    RAISE EXCEPTION 'This UTR was already submitted';
END;
$function$;

REVOKE ALL ON FUNCTION public.create_payment_request(text, text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.create_payment_request(text, text) TO authenticated;

COMMIT;
