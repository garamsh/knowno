-- The reading model of an assistant configuration (#1028, ADR 0300): no configuration that exists
-- names one, so a photo's step answers the conversation's model as before; a draft saved with one
-- keeps the conversation's, and a later save without it keeps it; a step then answers it; a setting
-- named in part, or a model that cannot run at its effort, saves nothing; no job starts and no draft
-- is applied without the key of its provider; the row stays append-only; and the revert.
begin;
select plan(20);

delete from private.assistant_configuration_labels where label = 'test';

-- A is an admin, so on 스페셜; B is on Free.
insert into auth.users (id, email, created_at) values
  ('00000000-0000-4000-8000-00000000000a', 'admin@example.com', now() - interval '90 days'),
  ('00000000-0000-4000-8000-00000000000b', 'user@example.com', now() - interval '90 days');
insert into private.admins (user_id) values ('00000000-0000-4000-8000-00000000000a');
insert into private.provider_keys (provider, secret_id, last_four)
  values ('openrouter', gen_random_uuid(), '1111')
  on conflict do nothing;
insert into storage.objects (bucket_id, name, owner_id) values
  ('assistant-photos', '00000000-0000-4000-8000-00000000000a/e0000000-0000-4000-8000-000000000001',
    '00000000-0000-4000-8000-00000000000a'),
  ('assistant-photos', '00000000-0000-4000-8000-00000000000b/e0000000-0000-4000-8000-000000000002',
    '00000000-0000-4000-8000-00000000000b');

create function pg_temp.config(plan text, label text) returns private.assistant_configurations
language sql stable as $$
  select c from private.assistant_configuration_labels as l
  join private.assistant_configurations as c on c.id = l.configuration_id
  where l.plan = config.plan and l.label = config.label;
$$;

-- Saves 스페셜's draft as service_role does for A, with a reading model or none.
create function pg_temp.save(model text, reading_provider text, reading_model text,
  reading_effort text) returns bigint language plpgsql as $$
declare
  saved bigint;
begin
  perform set_config('role', 'service_role', true);
  saved := public.save_assistant_configuration('00000000-0000-4000-8000-00000000000a', 'special',
    'openrouter', model, null, false, null, 'none', reading_provider, reading_model,
    reading_effort);
  perform set_config('role', 'none', true);
  return saved;
end;
$$;

-- Starts a job of the user whose id ends in [who] over photo [n], as service_role does.
create function pg_temp.start(who text, n integer) returns text language plpgsql as $$
declare
  verdict text;
begin
  perform set_config('role', 'service_role', true);
  select s.outcome into verdict from public.start_assistant_job(
    ('00000000-0000-4000-8000-00000000000' || who)::uuid,
    ('f0000000-0000-4000-8000-00000000000' || n)::uuid,
    array[('e0000000-0000-4000-8000-00000000000' || n)::uuid], '') as s;
  perform set_config('role', 'none', true);
  return verdict;
end;
$$;

create function pg_temp.next()
returns table (outcome text, provider text, model text, reasoning_effort text)
language plpgsql as $$
begin
  perform set_config('role', 'service_role', true);
  return query select n.outcome, n.provider, n.model, n.reasoning_effort
    from public.next_assistant_job_step() as n;
  perform set_config('role', 'none', true);
end;
$$;

create function pg_temp.activate(plan text) returns text language plpgsql as $$
declare
  verdict text;
begin
  perform set_config('role', 'authenticated', true);
  perform set_config('request.jwt.claims',
    '{"sub":"00000000-0000-4000-8000-00000000000a","role":"authenticated"}', true);
  verdict := public.admin_activate_assistant_configuration(plan);
  perform set_config('role', 'none', true);
  return verdict;
end;
$$;

grant execute on all functions in schema pg_temp to public;

-- What exists.

select is((select count(*) from private.assistant_configurations
    where num_nonnulls(reading_provider, reading_model, reading_effort) > 0), 0::bigint,
  'no configuration that exists names a reading model');
select ok((select count(*) from private.assistant_configurations) >= 4,
  'control: each plan has a configuration');
select is(pg_temp.start('b', 2), 'started', 'a user''s job starts on it');
select results_eq($$select * from pg_temp.next()$$,
  $$select 'step'::text, (c).provider, (c).model, (c).reasoning_effort
    from (select pg_temp.config('free', 'active') as c) as active$$,
  'and its photo is read by the conversation''s model');

-- A draft with a reading model.

select is(pg_temp.save('vendor/talk', 'openrouter', 'vendor/read', null), null,
  'a reading model named without its effort saves nothing');
select is(pg_temp.save('vendor/talk', 'anthropic', 'claude-opus-5-5', 'none'), null,
  'nor does one that cannot run at its effort');
select throws_ok($$select pg_temp.save('vendor/talk', 'openrouter', 'read', 'none')$$, '23514', null,
  'nor one that is not of its provider''s form');
select isnt(pg_temp.save('vendor/talk', 'openrouter', 'vendor/read', 'low'), null,
  'control: one named whole is saved');
select results_eq(
  $$select (c).model, (c).reasoning_effort, (c).reading_provider, (c).reading_model,
      (c).reading_effort from (select pg_temp.config('special', 'test') as c) as draft$$,
  $$values ('vendor/talk', 'none', 'openrouter', 'vendor/read', 'low')$$,
  'the draft keeps the two models apart');
select results_eq(
  $$select detail ->> 'model', detail ->> 'reading_model' from private.admin_audit
    where action = 'save_assistant_configuration' order by id desc limit 1$$,
  $$values ('vendor/talk', 'vendor/read')$$, 'and the save''s record names both');
select throws_ok($$update private.assistant_configurations set reading_model = 'vendor/other'
    where reading_model = 'vendor/read'$$, '55000', null, 'a saved reading model is not changed');

select is(pg_temp.start('a', 1), 'started', 'the admin''s job starts on the draft');
select results_eq($$select * from pg_temp.next()$$,
  $$values ('step', 'openrouter', 'vendor/read', 'low')$$,
  'and its photo is read by the reading model');

select isnt(pg_temp.save('vendor/later', null, null, null), null,
  'a save that names no reading model');
select results_eq(
  $$select (c).model, (c).reading_model from (select pg_temp.config('special', 'test') as c) as d$$,
  $$values ('vendor/later', 'vendor/read')$$, 'keeps the draft''s');

-- The reading model's provider needs its key as the conversation's does.

select pg_temp.save('vendor/talk', 'anthropic', 'claude-reader', 'low');
delete from private.assistant_jobs;
select is(pg_temp.start('a', 1), 'unavailable',
  'no job starts while the reading model''s provider has no key');
select is(pg_temp.activate('special'), 'no_key', 'and the draft is not applied');
insert into private.provider_keys (provider, secret_id, last_four)
  values ('anthropic', gen_random_uuid(), '2222');
select is(pg_temp.activate('special'), 'activated', 'control: with the key it is');

-- The revert, after those of the photos read again, of the month's cost and of the refinements, which
-- read the reading model.

select private.revert_rereads();
drop function private.revert_rereads();
select private.revert_ai_cost_limits();
drop function private.revert_ai_cost_limits();
select private.revert_refinements();
drop function private.revert_refinements();
-- The later cost function reads the reading model, so its revert runs first.
select private.revert_admin_costs();
drop function private.revert_admin_costs();
select lives_ok($$select private.revert_assistant_reading_model()$$, 'the revert runs');
select results_eq(
  $$select (select count(*) from information_schema.columns
      where table_schema = 'private' and table_name = 'assistant_configurations'
        and column_name like 'reading%'),
    (select array_agg(p.pronargs) from pg_proc as p
      where p.proname = 'save_assistant_configuration'),
    (select count(*) from pg_proc as p join pg_namespace as n on n.oid = p.pronamespace
      where n.nspname in ('public', 'private') and p.prosrc like '%reading\_model%'
        and p.proname <> 'revert_assistant_reading_model'),
    has_function_privilege('service_role',
      'public.save_assistant_configuration(uuid, text, text, text, bigint, boolean, integer, text)',
      'execute')$$,
  $$values (0::bigint, array[8::smallint], 0::bigint, true)$$,
  'the columns are gone and the five functions are as they were');

select * from finish();
rollback;
