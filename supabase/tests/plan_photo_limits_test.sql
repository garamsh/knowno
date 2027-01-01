-- What Free and Plus each allow (ADR 0360, ADR 0367): the two plans sold at the version in effect
-- now and the PDF size each opens, the same to every signed-in caller whatever their plan, gifts and
-- photos, and to no one else.
begin;
select plan(14);

-- F is on Free and has a gift and a photo, P is on Pro, A is an admin.
insert into auth.users (id, email, created_at) values
  ('00000000-0000-4000-8000-00000000000a', 'admin@example.com', now() - interval '90 days'),
  ('00000000-0000-4000-8000-00000000000c', 'p@example.com', now() - interval '90 days'),
  ('00000000-0000-4000-8000-00000000000f', 'f@example.com', now() - interval '90 days');
insert into private.admins (user_id) values ('00000000-0000-4000-8000-00000000000a');
delete from private.plan_versions where plan in ('free', 'pro');
insert into private.plan_versions (plan, quota, amount, starts_at) values
  ('free', 'monthly', 3, now() - interval '100 days'),
  ('pro', 'monthly', 100, now() - interval '100 days');
insert into private.user_plans (user_id, plan, version_id)
  values ('00000000-0000-4000-8000-00000000000c', 'pro', (private.plan_version_at('pro', now())).id);
insert into private.gifts
  (user_id, kind, amount, reason, request_id, starts_at, ends_at, given_by)
  values ('00000000-0000-4000-8000-00000000000f', 'photos', 20, 'test', gen_random_uuid(), now(),
    now() + interval '10 days', '00000000-0000-4000-8000-00000000000a');
insert into public.extraction_usage (user_id) values ('00000000-0000-4000-8000-00000000000f');

-- What the function answers [who], signed in.
create function pg_temp.limits(who text) returns text language plpgsql as $$
declare
  answer text;
begin
  perform set_config('role', 'authenticated', true);
  perform set_config('request.jwt.claims', jsonb_build_object(
    'sub', '00000000-0000-4000-8000-00000000000' || who, 'role', 'authenticated')::text, true);
  select string_agg(format('%s %s %s', l.plan, l.photo_limit, l.period), ', ') into answer
    from public.plan_photo_limits() as l;
  perform set_config('role', 'none', true);
  return answer;
end;
$$;

select is(pg_temp.limits(who), 'free 3 month, pro 100 month', label)
from (values ('f', 'a Free user with a gift and a photo counted reads both plans'' own numbers'),
  ('c', 'a Pro user the same'), ('a', 'and an admin')) as u (who, label);

-- now() stands still in a transaction, so a version's start is moved instead.
insert into private.plan_versions (plan, quota, amount, starts_at)
  values ('free', 'monthly', 1, now() + interval '1 microsecond');
select is(pg_temp.limits('f'), 'free 3 month, pro 100 month',
  'a version not yet started is not answered');
update private.plan_versions set starts_at = now() where plan = 'free' and amount = 1;
select is(pg_temp.limits('f'), 'free 1 month, pro 100 month',
  'from its start it is, to a user of an earlier sign-up too');

insert into private.plan_versions (plan, quota, amount, starts_at)
  values ('pro', 'daily', 30, now());
select is(pg_temp.limits('c'), 'free 1 month, pro 30 day', 'a daily limit is answered by the day');

savepoint versions;
delete from private.user_plans;
delete from private.plan_versions where plan = 'pro';
select is(pg_temp.limits('f'), 'free 1 month', 'a plan without a version has no row');
rollback to savepoint versions;

-- The PDF size of each plan, beside a size of another plan that is never answered.
create function pg_temp.sizes(who text) returns text language plpgsql as $$
declare
  answer text;
begin
  perform set_config('role', 'authenticated', true);
  perform set_config('request.jwt.claims', jsonb_build_object(
    'sub', '00000000-0000-4000-8000-00000000000' || who, 'role', 'authenticated')::text, true);
  select string_agg(format('%s %s', l.plan, coalesce(l.pdf_max_mb::text, 'none')), ', ')
    into answer from public.plan_photo_limits() as l;
  perform set_config('role', 'none', true);
  return answer;
end;
$$;
delete from private.photo_terms;
insert into private.photo_terms (plan, pick_photos, pick_pdf_pages, pdf_max_mb, pdf_open) values
  ('free', 1, 1, 11, true), ('pro', 10, 20, 33, true), ('special', 10, 20, 44, true);
select is(pg_temp.sizes(who), 'free 11, pro 33', label)
from (values ('f', 'a Free user reads the PDF size of both plans'),
  ('a', 'an admin, whose own plan opens larger ones, the same')) as u (who, label);
update private.photo_terms set pdf_open = false where plan = 'pro';
select is(pg_temp.sizes('f'), 'free 11, pro none', 'a plan that opens no PDF has no size');
delete from private.photo_terms where plan = 'pro';
select is(pg_temp.sizes('f') || '; ' || pg_temp.limits('f'),
  'free 11, pro none; free 1 month, pro 30 day', 'nor has one without terms, which keeps its photos');

select set_eq(
  $$select r.grantee from unnest(array['anon', 'authenticated', 'service_role']) as r (grantee)
    where has_function_privilege(r.grantee, 'public.plan_photo_limits()', 'execute')$$,
  $$values ('authenticated')$$, 'authenticated alone executes it, PUBLIC not through anon');
set local role anon;
set local request.jwt.claims to '{"role":"anon"}';
select throws_ok($$select * from public.plan_photo_limits()$$, '42501', null,
  'signed out, it is refused');
reset role;
select ok(
  (select prosecdef and proconfig = array['search_path=""'] from pg_proc
   where oid = 'public.plan_photo_limits()'::regprocedure),
  'it runs as its owner with an empty search_path');

select * from finish();
rollback;
