-- DANGER: ONLY run this if Bill Buddy told you to. It DELETES all Bill Buddy app data
-- (bills, udhar, expenses, payments, referrals, profiles). Login accounts stay.
-- After this, run setup.sql again.
drop trigger if exists t_new_user on auth.users;
drop table if exists referrals,payment_requests,expenses,udhar_payments,udhar,bill_payments,bills,app_settings,plans,admins,profiles cascade;
drop function if exists is_admin(),is_active(uuid),add_months_to(uuid,int),claim_referral(text),on_first_bill(),create_payment_request(text,text),admin_decide_payment(uuid,boolean),admin_set_suspended(uuid,boolean),admin_set_setting(text,text),admin_stats(),admin_users(),admin_payments(),admin_referrals() cascade;
