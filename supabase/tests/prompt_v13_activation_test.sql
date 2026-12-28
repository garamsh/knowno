-- The activation of prompt v13 (20261227120000_activate_prompt_v13.sql, ADR 0363): each plan is
-- served prompt_v13.ts's text on the provider and model it had, a draft stays, no saved version or
-- configuration changes, and `private.revert_prompt_v13()` serves each plan what it was served
-- before, leaving a plan an admin has configured since.
begin;
select plan(15);

-- What each plan's active configuration is.
create function pg_temp.active()
returns table (plan text, id bigint, provider text, model text, prompt_version_id bigint)
language sql stable as $$
  select l.plan, c.id, c.provider, c.model, c.prompt_version_id
  from private.ai_configuration_labels as l
  join private.ai_configurations as c on c.id = l.configuration_id
  where l.label = 'active'
$$;
create temp table v13 as
  select v.id, v.text from private.prompt_versions as v where v.note = 'prompt v13 (ADR 0363)';

select is((select count(*) from v13)::int, 1, 'the migration saves one version');
select ok((select text from v13) like 'You turn study material into flashcards%'
  and (select text from v13) like '%# Cards not to make%', 'which holds the prompt');
select results_eq($$select plan, prompt_version_id from pg_temp.active() order by plan$$,
  $$select p.plan, v13.id from v13, (values ('free'), ('max'), ('pro'), ('special')) as p (plan)$$,
  'every plan is served it');

-- As production may be: a plan on another provider, model and version, and a draft.
select private.revert_prompt_v13();
with c as (
  insert into private.ai_configurations (plan, provider, model, prompt_version_id) values
    ('free', 'openrouter', 'vendor/free-model', 1), ('pro', 'anthropic', 'pro-model', 2)
  returning id, plan
)
update private.ai_configuration_labels as l set configuration_id = c.id
  from c where l.plan = c.plan and l.label = 'active';
with c as (
  insert into private.ai_configurations (plan, provider, model, prompt_version_id)
    values ('pro', 'openai', 'draft-model', 1) returning id
)
insert into private.ai_configuration_labels (plan, label, configuration_id)
  select 'pro', 'test', c.id from c;
delete from private.admin_audit;
create temp table before as select * from pg_temp.active();
create temp table saved as
  select (select count(*) from private.prompt_versions) as versions,
    (select count(*) from private.ai_configurations) as configurations;
select isnt((select prompt_version_id from before where plan = 'free'),
  (select prompt_version_id from before where plan = 'pro'), 'setup: two plans send two versions');

select private.activate_prompt_v13();
create temp table latest as select max(id) as id from private.prompt_versions;
select is((select v.text from private.prompt_versions as v, latest where v.id = latest.id),
  (select text from v13), 'activating again saves the same text as a new version');
select results_eq(
  $$select plan, provider, model, prompt_version_id from pg_temp.active() order by plan$$,
  $$select b.plan, b.provider, b.model, latest.id from before as b, latest order by b.plan$$,
  'each plan keeps its own provider and model and sends the new version');
select results_eq(
  $$select c.model, c.prompt_version_id from private.ai_configuration_labels as l
    join private.ai_configurations as c on c.id = l.configuration_id where l.label = 'test'$$,
  $$values ('draft-model', 1::bigint)$$, 'an admin''s draft stays as it was');
select results_eq(
  $$select (select count(*) from private.prompt_versions) - versions,
      (select count(*) from private.ai_configurations) - configurations from saved$$,
  $$values (1::bigint, 4::bigint)$$, 'one version and a configuration a plan are added, none removed');
select results_eq(
  $$select a.target_id, a.action, a.admin_id, (a.detail ->> 'configuration_before')::bigint,
      (a.detail ->> 'configuration_id')::bigint, (a.detail ->> 'prompt_version_id')::bigint
    from private.admin_audit as a order by a.target_id$$,
  $$select b.plan, 'activate_ai_configuration', null::uuid, b.id, n.id, latest.id
    from before as b join pg_temp.active() as n on n.plan = b.plan, latest order by b.plan$$,
  'the audit log records each plan''s change with the configuration before');

-- The revert, after an admin gave Max a configuration of its own.
with c as (
  insert into private.ai_configurations (plan, provider, model, prompt_version_id)
    values ('max', 'openai', 'max-later', 1) returning id
)
update private.ai_configuration_labels as l set configuration_id = c.id
  from c where l.plan = 'max' and l.label = 'active';
select private.revert_prompt_v13();
select results_eq(
  $$select plan, id from pg_temp.active() where plan <> 'max' order by plan$$,
  $$select plan, id from before where plan <> 'max' order by plan$$,
  'the revert serves each plan the configuration it had');
select results_eq($$select model, prompt_version_id from pg_temp.active() where plan = 'max'$$,
  $$values ('max-later', 1::bigint)$$, 'and leaves the plan an admin configured since');
select is((select count(*) from private.admin_audit where admin_email = 'migration (prompt v13 reverted)')::int,
  3, 'recording each plan it changed');
select is((select count(*) from private.prompt_versions as v, latest where v.id = latest.id)::int, 1,
  'the version stays saved');
select private.revert_prompt_v13();
select is((select count(*) from private.admin_audit where admin_email = 'migration (prompt v13 reverted)')::int,
  3, 'a second revert changes nothing');

set local role authenticated;
select throws_ok($$select private.revert_prompt_v13()$$, '42501', null, 'no signed-in user can run it');
reset role;

select * from finish();
rollback;
