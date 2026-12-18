-- SAFETY GATE: legacy bootstrap script for an EMPTY Bill Buddy project only.
-- The live project already has reviewed migrations. Do NOT rerun this on an existing database.
DO $$
BEGIN
  IF to_regclass('public.profiles') IS NOT NULL
     OR to_regclass('public.bills') IS NOT NULL
     OR to_regclass('public.payment_requests') IS NOT NULL
     OR to_regclass('public.plans') IS NOT NULL THEN
    RAISE EXCEPTION 'Blocked: setup.sql is a legacy bootstrap and must not be rerun on an existing Bill Buddy database. Use reviewed migrations only.';
  END IF;
END;
$$;

-- Bill Buddy V6 setup. Safe to run more than once.
create table if not exists profiles(id uuid primary key references auth.users on delete cascade,name text,email text,email_norm text unique,language text default 'en',theme text default 'default',trial_ends_at timestamptz default now()+interval '7 days',premium_until timestamptz,suspended boolean default false,referral_code text unique,referred_by uuid,created_at timestamptz default now());
create table if not exists plans(id text primary key,name text,months int,price int,sort int);

create table if not exists admins(email text primary key);

create table if not exists app_settings(key text primary key,value text);

create table if not exists bills(id uuid primary key default gen_random_uuid(),user_id uuid not null default auth.uid() references auth.users on delete cascade,name text not null check(char_length(name)between 1 and 80),amount numeric not null check(amount>0),due_date date not null,repeat text default 'monthly' check(repeat in('once','weekly','monthly','quarterly','yearly')),remind_days int default 3 check(remind_days between 0 and 30),done boolean default false,created_at timestamptz default now());
create table if not exists bill_payments(id uuid primary key default gen_random_uuid(),user_id uuid not null default auth.uid() references auth.users on delete cascade,bill_id uuid,name text,amount numeric,paid_on date default current_date);
create table if not exists udhar(id uuid primary key default gen_random_uuid(),user_id uuid not null default auth.uid() references auth.users on delete cascade,kind text check(kind in('lent','borrowed')),person text not null,amount numeric not null check(amount>0),return_date date,created_at timestamptz default now());
create table if not exists udhar_payments(id uuid primary key default gen_random_uuid(),user_id uuid not null default auth.uid() references auth.users on delete cascade,udhar_id uuid references udhar on delete cascade,amount numeric not null check(amount>0),paid_on date default current_date);
create table if not exists expenses(id uuid primary key default gen_random_uuid(),user_id uuid not null default auth.uid() references auth.users on delete cascade,name text not null check(char_length(name)between 1 and 80),amount numeric not null check(amount>0),spent_on date not null default current_date,category text default 'Other',note text,created_at timestamptz default now());
create table if not exists payment_requests(id uuid primary key default gen_random_uuid(),code text unique,user_id uuid not null references auth.users on delete cascade,plan_id text references plans,amount int,utr text unique,status text default 'pending' check(status in('pending','approved','rejected')),decided_by text,decided_at timestamptz,created_at timestamptz default now());
create table if not exists referrals(id uuid primary key default gen_random_uuid(),referrer uuid,referred uuid unique,joined_at timestamptz default now(),first_bill_at timestamptz,status text default 'pending');

-- ===== REPAIR BLOCK: adds any missing columns to tables that already exist (never deletes data) =====
alter table if exists profiles add column if not exists name text,add column if not exists email text,add column if not exists email_norm text,add column if not exists language text default 'en',add column if not exists theme text default 'default',add column if not exists trial_ends_at timestamptz default now()+interval '7 days',add column if not exists premium_until timestamptz,add column if not exists suspended boolean default false,add column if not exists referral_code text,add column if not exists referred_by uuid,add column if not exists created_at timestamptz default now();
alter table if exists plans add column if not exists name text,add column if not exists months int,add column if not exists price int,add column if not exists sort int;
alter table if exists bills add column if not exists name text,add column if not exists amount numeric,add column if not exists due_date date,add column if not exists repeat text default 'monthly',add column if not exists remind_days int default 3,add column if not exists done boolean default false,add column if not exists created_at timestamptz default now();
alter table if exists bill_payments add column if not exists bill_id uuid,add column if not exists name text,add column if not exists amount numeric,add column if not exists paid_on date default current_date;
alter table if exists udhar add column if not exists kind text,add column if not exists person text,add column if not exists amount numeric,add column if not exists return_date date,add column if not exists created_at timestamptz default now();
alter table if exists udhar_payments add column if not exists udhar_id uuid,add column if not exists amount numeric,add column if not exists paid_on date default current_date;
alter table if exists expenses add column if not exists name text,add column if not exists amount numeric,add column if not exists spent_on date default current_date,add column if not exists category text default 'Other',add column if not exists note text,add column if not exists created_at timestamptz default now();
alter table if exists payment_requests add column if not exists code text,add column if not exists plan_id text,add column if not exists amount int,add column if not exists utr text,add column if not exists status text default 'pending',add column if not exists decided_by text,add column if not exists decided_at timestamptz,add column if not exists created_at timestamptz default now();
alter table if exists referrals add column if not exists referrer uuid,add column if not exists referred uuid,add column if not exists joined_at timestamptz default now(),add column if not exists first_bill_at timestamptz,add column if not exists status text default 'pending';
alter table if exists app_settings add column if not exists value text;
create or replace function norm_email(e text) returns text language sql immutable as $$select case when split_part(lower(e),'@',2) in('gmail.com','googlemail.com') then replace(split_part(split_part(lower(e),'@',1),'+',1),'.','')||'@gmail.com' else lower(e) end$$;
create or replace function is_admin() returns boolean language sql stable security definer as $$select exists(select 1 from admins a join profiles p on norm_email(p.email)=norm_email(a.email) where p.id=auth.uid())$$;
create or replace function is_active(u uuid) returns boolean language sql stable security definer as $$select exists(select 1 from profiles where id=u and not suspended and (trial_ends_at>now() or premium_until>now()))$$;
create or replace function on_new_user() returns trigger language plpgsql security definer as $$begin
insert into profiles(id,name,email,email_norm,referral_code) values(new.id,coalesce(new.raw_user_meta_data->>'name',split_part(new.email,'@',1)),lower(new.email),norm_email(new.email),upper(substr(md5(random()::text||new.id::text),1,8))) on conflict do nothing;return new;end$$;
drop trigger if exists t_new_user on auth.users;create trigger t_new_user after insert on auth.users for each row execute function on_new_user();
create or replace function add_months_to(u uuid,m int) returns void language sql security definer as $$update profiles set premium_until=greatest(coalesce(premium_until,now()),now())+(m||' months')::interval where id=u$$;
create or replace function claim_referral(c text) returns text language plpgsql security definer as $$declare r uuid;me profiles;begin
select * into me from profiles where id=auth.uid();select id into r from profiles where referral_code=upper(c);
if r is null or r=me.id then return 'invalid';end if;
if me.created_at<now()-interval '2 days' or exists(select 1 from bills where user_id=me.id) then return 'not_new';end if;
insert into referrals(referrer,referred) values(r,me.id) on conflict do nothing;update profiles set referred_by=r where id=me.id and referred_by is null;return 'ok';end$$;
create or replace function on_first_bill() returns trigger language plpgsql security definer as $$declare rf referrals;cap int;begin
if (select count(*) from bills where user_id=new.user_id)>1 then return new;end if;
select * into rf from referrals where referred=new.user_id and status='pending';
if found then select value::int into cap from app_settings where key='referral_cap';
if (select count(*) from referrals where referrer=rf.referrer and status='rewarded')>=cap then update referrals set status='capped',first_bill_at=now() where id=rf.id;
else perform add_months_to(rf.referrer,1);perform add_months_to(new.user_id,1);update referrals set status='rewarded',first_bill_at=now() where id=rf.id;end if;end if;return new;end$$;
drop trigger if exists t_first_bill on bills;create trigger t_first_bill after insert on bills for each row execute function on_first_bill();
create or replace function create_payment_request(p text,u text) returns text language plpgsql security definer as $$declare pr plans;c text;begin
u:=upper(trim(u));if u !~ '^[A-Z0-9]{8,30}$' then raise exception 'Invalid UTR';end if;
if (select count(*) from payment_requests where user_id=auth.uid() and status='pending')>=3 then raise exception 'Max 3 pending requests';end if;
select * into pr from plans where id=p;if not found then raise exception 'Bad plan';end if;
c:='BB-'||to_char(now(),'DDMMYY')||'-'||upper(substr(md5(random()::text),1,6));
insert into payment_requests(code,user_id,plan_id,amount,utr) values(c,auth.uid(),p,pr.price,u);return c;exception when unique_violation then raise exception 'This UTR was already submitted';end$$;
create or replace function admin_decide_payment(rid uuid,ok boolean) returns void language plpgsql security definer as $$declare r payment_requests;begin
if not is_admin() then raise exception 'Not allowed';end if;select * into r from payment_requests where id=rid and status='pending';if not found then raise exception 'Not pending';end if;
if ok then perform add_months_to(r.user_id,(select months from plans where id=r.plan_id));end if;
update payment_requests set status=case when ok then 'approved' else 'rejected' end,decided_by=(select email from profiles where id=auth.uid()),decided_at=now() where id=rid;end$$;
create or replace function admin_set_suspended(u uuid,s boolean) returns void language plpgsql security definer as $$begin if not is_admin() then raise exception 'Not allowed';end if;update profiles set suspended=s where id=u;end$$;
create or replace function admin_set_setting(k text,v text) returns void language plpgsql security definer as $$begin if not is_admin() then raise exception 'Not allowed';end if;if k not in('upi_id','referral_cap') then raise exception 'Bad key';end if;update app_settings set value=v where key=k;end$$;
create or replace function admin_stats() returns json language plpgsql security definer as $$begin if not is_admin() then raise exception 'Not allowed';end if;return json_build_object('users',(select count(*) from profiles),'trial',(select count(*) from profiles where trial_ends_at>now() and coalesce(premium_until,now())<=now()),'premium',(select count(*) from profiles where premium_until>now()),'expired',(select count(*) from profiles where trial_ends_at<=now() and coalesce(premium_until,now())<=now()),'suspended',(select count(*) from profiles where suspended),'pending',(select count(*) from payment_requests where status='pending'),'revenue',(select coalesce(sum(amount),0) from payment_requests where status='approved'),'rewarded',(select count(*) from referrals where status='rewarded'));end$$;
create or replace function admin_users() returns setof profiles language plpgsql security definer as $$begin if not is_admin() then raise exception 'Not allowed';end if;return query select * from profiles order by created_at desc limit 500;end$$;
create or replace function admin_payments() returns table(id uuid,code text,name text,email text,amount int,utr text,status text,created_at timestamptz,plan text) language plpgsql security definer as $$begin if not is_admin() then raise exception 'Not allowed';end if;return query select r.id,r.code,p.name,p.email,r.amount,r.utr,r.status,r.created_at,r.plan_id from payment_requests r join profiles p on p.id=r.user_id order by r.created_at desc limit 500;end$$;
create or replace function admin_referrals() returns table(referrer text,referred text,joined_at timestamptz,first_bill_at timestamptz,status text) language plpgsql security definer as $$begin if not is_admin() then raise exception 'Not allowed';end if;return query select a.email,b.email,r.joined_at,r.first_bill_at,r.status from referrals r join profiles a on a.id=r.referrer join profiles b on b.id=r.referred order by r.joined_at desc;end$$;
do $$declare t text;begin foreach t in array array['profiles','plans','admins','app_settings','bills','bill_payments','udhar','udhar_payments','expenses','payment_requests','referrals'] loop execute format('alter table %I enable row level security',t);end loop;end$$;
drop policy if exists p_sel on profiles;create policy p_sel on profiles for select using(id=auth.uid());
drop policy if exists p_upd on profiles;create policy p_upd on profiles for update using(id=auth.uid());
drop policy if exists pl_sel on plans;create policy pl_sel on plans for select using(true);
drop policy if exists s_sel on app_settings;create policy s_sel on app_settings for select using(key='upi_id');
drop policy if exists pr_sel on payment_requests;create policy pr_sel on payment_requests for select using(user_id=auth.uid());
drop policy if exists rf_sel on referrals;create policy rf_sel on referrals for select using(referrer=auth.uid() or referred=auth.uid());
do $$declare t text;begin foreach t in array array['bills','bill_payments','udhar','udhar_payments','expenses'] loop
execute format('drop policy if exists %1$s_sel on %1$s;create policy %1$s_sel on %1$s for select using(user_id=auth.uid())',t);
execute format('drop policy if exists %1$s_del on %1$s;create policy %1$s_del on %1$s for delete using(user_id=auth.uid())',t);
execute format('drop policy if exists %1$s_ins on %1$s;create policy %1$s_ins on %1$s for insert with check(user_id=auth.uid() and is_active(auth.uid()))',t);
execute format('drop policy if exists %1$s_upd on %1$s;create policy %1$s_upd on %1$s for update using(user_id=auth.uid() and is_active(auth.uid()))',t);
execute format('grant select,insert,update,delete on %I to authenticated',t);end loop;end$$;
revoke all on profiles from authenticated;grant select on profiles to authenticated;grant update(name,language,theme) on profiles to authenticated;
grant select on plans,app_settings,payment_requests,referrals to authenticated;
grant execute on function is_admin(),claim_referral(text),create_payment_request(text,text),admin_decide_payment(uuid,boolean),admin_set_suspended(uuid,boolean),admin_set_setting(text,text),admin_stats(),admin_users(),admin_payments(),admin_referrals() to authenticated;

-- ===== STARTING DATA (safe to repeat) =====
insert into plans(id,name,months,price,sort) values('m1','1 Month',1,50,1),('m6','6 Months',6,100,2),('m12','12 Months',12,180,3) on conflict (id) do update set name=excluded.name,months=excluded.months,price=excluded.price,sort=excluded.sort;
insert into admins(email) values('official.billbuddy@gmail.com') on conflict do nothing;
insert into app_settings(key,value) values('upi_id','9773392243@axl'),('referral_cap','10') on conflict (key) do nothing;
update profiles p set email=lower(u.email) from auth.users u where u.id=p.id and p.email is null;
update profiles set email_norm=norm_email(email) where email_norm is null and email is not null;
update profiles set referral_code=upper(substr(md5(random()::text||id::text),1,8)) where referral_code is null;
update profiles set name=split_part(email,'@',1) where name is null and email is not null;
insert into profiles(id,name,email,email_norm,referral_code) select u.id,coalesce(u.raw_user_meta_data->>'name',split_part(u.email,'@',1)),lower(u.email),norm_email(u.email),upper(substr(md5(random()::text||u.id::text),1,8)) from auth.users u where not exists(select 1 from profiles p where p.id=u.id) on conflict do nothing;
notify pgrst,'reload schema';
