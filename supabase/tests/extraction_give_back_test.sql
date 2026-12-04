-- give_back_extraction (ADR 0268): a marked photo stops counting against the limit in
-- begin_extraction, extraction_allowance, my_plan and admin_user_plan, while its usage row and its
-- call record stay. Only service_role may call it, once for each photo.
begin;
select plan(10);

-- An OpenRouter key in Vault, so Free's OpenRouter configuration can be served (ADR 0162).
insert into private.provider_keys (provider, secret_id, last_four)
  values ('openrouter', vault.create_secret('sk-or-test-key-0000'), '0000');
delete from private.plan_versions where plan = 'free';
insert into private.plan_versions (plan, quota, amount, starts_at) values
  ('free', 'monthly', 1, date_trunc('month', now(), 'Asia/Seoul') - interval '40 days');
with c as (
  insert into private.ai_configurations (plan, provider, model, prompt_version_id)
  values ('free', 'openrouter', 'vendor/free-model', 1)
  returning id, plan
)
insert into private.ai_configuration_labels (plan, label, configuration_id)
  select c.plan, 'active', c.id from c
  on conflict (plan, label) do update set configuration_id = excluded.configuration_id;

insert into auth.users (id, email) values
  ('00000000-0000-4000-8000-00000000000a', 'admin@example.com'),
  ('00000000-0000-4000-8000-00000000000b', 'free@example.com');
insert into private.admins (user_id) values ('00000000-0000-4000-8000-00000000000a');

create function pg_temp.sign_in(who text) returns void
language plpgsql as $$
begin
  perform set_config('request.jwt.claims',
    json_build_object('sub', '00000000-0000-4000-8000-00000000000' || who, 'role', 'authenticated')::text,
    true);
end;
$$;

create temp table counted as
  select usage_id from public.begin_extraction('00000000-0000-4000-8000-00000000000b');

select is(
  (select allowed from public.begin_extraction('00000000-0000-4000-8000-00000000000b')),
  false, 'control: with the one photo counted, the next is refused');
select pg_temp.sign_in('b');
select is((select used from public.my_plan()), 1, 'control: and my_plan counts it');

select public.give_back_extraction((select usage_id from counted));

select is((select used from public.my_plan()), 0, 'my_plan leaves the given back photo out');
select is((select used from public.extraction_allowance()), 0, 'so does extraction_allowance');
select pg_temp.sign_in('a');
select is(
  (select used from public.admin_user_plan('00000000-0000-4000-8000-00000000000b')),
  0, 'so does the admin''s read of the plan');
select is(
  (select count(*)::integer from public.extraction_usage as u
    join private.extraction_calls as c on c.usage_id = u.id
    where u.id = (select usage_id from counted) and u.given_back_at is not null),
  1, 'the usage row and its call record stay, the row marked');
select is(
  (select allowed from public.begin_extraction('00000000-0000-4000-8000-00000000000b')),
  true, 'and the next photo is let through');
select throws_ok(
  'select public.give_back_extraction((select usage_id from counted))', 'P0002', null,
  'a photo is given back once');
select function_privs_are('public', 'give_back_extraction', array['bigint'], 'service_role',
  array['EXECUTE'], 'service_role may give back');
select function_privs_are('public', 'give_back_extraction', array['bigint'], 'authenticated',
  array[]::text[], 'a signed-in user may not');

select * from finish();
rollback;
