-- A plan's assistant configuration can name another model to read the chat's photos (#1028, ADR
-- 0294): `reading_provider`, `reading_model` and `reading_effort` on
-- `private.assistant_configurations`, all three null, as every row that exists is, where the
-- conversation's own model reads them.
--
-- Changes no row: no plan's model, prompt or label changes. It adds the three columns and replaces
-- five functions:
--   - `private.keep_assistant_configuration`, which holds the three as append-only as the rest;
--   - `public.next_assistant_job_step`, which answers a step with the reading model;
--   - `public.start_assistant_job`, `unavailable` while the reading model's provider has no key;
--   - `public.save_assistant_configuration`, which takes the three as trailing arguments: left
--     null, they are kept from the draft or else the active configuration, as its other settings;
--   - `public.admin_activate_assistant_configuration`, `no_key` while either provider has no key.
--
-- Revert, run once against production before `private.revert_assistant_photo_job_cleanup()`,
-- `private.revert_assistant_photo_jobs()` and `private.revert_assistant()` if those are run too:
-- `select private.revert_assistant_reading_model();`, then
-- `drop function private.revert_assistant_reading_model();`. It puts the five functions back as the
-- migrations before made them and drops the columns: a configuration that named a reading model
-- reads photos with its conversation's.

alter table private.assistant_configurations
  add column reading_provider text
    check (reading_provider in ('openrouter', 'openai', 'anthropic')),
  add column reading_model text,
  add column reading_effort text
    check (reading_effort in ('none', 'low', 'medium', 'high')),
  add constraint assistant_configurations_reading_check check (
    num_nulls(reading_provider, reading_model, reading_effort) in (0, 3)
    and (reading_model is null
      or (private.model_fits(reading_provider, reading_model)
        and private.assistant_effort_fits(reading_provider, reading_model, reading_effort))));

-- Refuses any change to a configuration but its author's removal, which deleting that account sets.
create or replace function private.keep_assistant_configuration() returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if tg_op = 'UPDATE' and new.id = old.id and new.plan = old.plan
    and new.provider = old.provider and new.model = old.model
    and new.prompt_version_id = old.prompt_version_id and new.web_search = old.web_search
    and new.max_searches = old.max_searches and new.reasoning_effort = old.reasoning_effort
    and (new.reading_provider, new.reading_model, new.reading_effort)
      is not distinct from (old.reading_provider, old.reading_model, old.reading_effort)
    and new.created_at = old.created_at and new.created_by is null
  then
    return new;
  end if;
  raise exception 'assistant configurations are append-only' using errcode = '55000';
end;
$$;

-- Takes the next photo to read off the queue and begins its step, as
-- `20261109170000_assistant_photo_job_cleanup.sql` made it, answering the model that reads the
-- photos of the job's configuration: its reading model, or its conversation's when it names none.
create or replace function public.next_assistant_job_step()
returns table (
  outcome text, pending bigint, step_id bigint, job_id uuid, user_id uuid, photo_id uuid,
  photo_position integer, attempt integer, plan text, configuration_id bigint, provider text,
  model text, reasoning_effort text, instructions text
)
language plpgsql
security definer
set search_path = ''
as $$
declare
  message record;
  job private.assistant_jobs;
  photo private.assistant_job_photos;
  config private.assistant_configurations;
  budget bigint;
  step bigint;
begin
  loop
    select r.msg_id, r.message as body into message
      from pgmq.read('assistant_photo_reads', 150, 1) as r;
    if not found then
      return query select 'empty'::text,
        (select m.queue_length from pgmq.metrics('assistant_photo_reads') as m),
        null::bigint, null::uuid, null::uuid, null::uuid, null::integer, null::integer,
        null::text, null::bigint, null::text, null::text, null::text, null::text;
      return;
    end if;
    select j.* into job from private.assistant_jobs as j
      where j.id = (message.body ->> 'job_id')::uuid;
    if not found then
      perform pgmq.delete('assistant_photo_reads', message.msg_id);
      continue;
    end if;
    if not pg_try_advisory_xact_lock(hashtextextended(job.user_id::text, 7)) then
      perform pgmq.set_vt('assistant_photo_reads', message.msg_id, 5);
      continue;
    end if;
    select p.* into photo from private.assistant_job_photos as p
      where p.job_id = job.id and p.position = (message.body ->> 'position')::integer;
    if not found or photo.status <> 'queued' or photo.message_id <> message.msg_id
        or job.status <> 'running' then
      perform pgmq.delete('assistant_photo_reads', message.msg_id);
      continue;
    end if;
    if (select count(*) from private.assistant_job_steps as s
        where s.user_id = job.user_id and s.outcome is null
          and s.created_at > now() - interval '150 seconds') >= 3 then
      perform pgmq.set_vt('assistant_photo_reads', message.msg_id, 5);
      continue;
    end if;
    select b.daily_tokens into budget from private.assistant_token_budgets as b
      where b.plan = job.plan;
    if photo.attempts >= 3
        or (budget is not null and private.assistant_tokens_today(job.user_id) >= budget) then
      update private.assistant_job_photos as p
        set status = case when photo.attempts >= 3 then 'failed' else 'skipped' end,
          message_id = null
        where p.job_id = job.id and p.position = photo.position;
      perform pgmq.delete('assistant_photo_reads', message.msg_id);
      perform private.end_assistant_job_if_read(job.id);
      continue;
    end if;
    update private.assistant_job_photos as p set attempts = p.attempts + 1
      where p.job_id = job.id and p.position = photo.position;
    insert into private.assistant_job_steps (user_id, job_id, position, plan, configuration_id)
      values (job.user_id, job.id, photo.position, job.plan, job.configuration_id)
      returning assistant_job_steps.id into step;
    select c.* into config from private.assistant_configurations as c
      where c.id = job.configuration_id;
    return query select 'step'::text, null::bigint, step, job.id, job.user_id, photo.photo_id,
      photo.position, photo.attempts + 1, job.plan, config.id,
      coalesce(config.reading_provider, config.provider),
      coalesce(config.reading_model, config.model),
      coalesce(config.reading_effort, config.reasoning_effort), job.instructions;
    return;
  end loop;
end;
$$;

-- Starts a job as `20261105210000_assistant_photo_jobs.sql` made it, `unavailable` when the
-- provider of the model that reads the photos has no key.
create or replace function public.start_assistant_job(
  user_id uuid, job_id uuid, photo_ids uuid[], instructions text
)
returns table (outcome text, plan text, token_budget bigint, tokens_used bigint)
language plpgsql
security definer
set search_path = ''
as $$
declare
  entitled text;
  admin boolean;
  config private.assistant_configurations;
  budget bigint;
  charged bigint;
  verdict text;
  photo uuid;
  place integer := 0;
begin
  perform pg_advisory_xact_lock(hashtextextended(start_assistant_job.user_id::text, 7));
  select e.plan into entitled from private.entitlement_of(start_assistant_job.user_id) as e;
  if not found then
    return;
  end if;
  admin := exists (
    select from private.admins as a where a.user_id = start_assistant_job.user_id);
  select c.* into config
  from private.assistant_configuration_labels as l
  join private.assistant_configurations as c on c.id = l.configuration_id
  where l.plan = entitled and (l.label = 'active' or (l.label = 'test' and admin))
  order by l.label = 'test' desc
  limit 1;
  if not found then
    return;
  end if;
  select b.daily_tokens into budget from private.assistant_token_budgets as b
    where b.plan = entitled;
  if not found then
    return;
  end if;
  charged := private.assistant_tokens_today(start_assistant_job.user_id);
  if not exists (select from private.provider_keys as k
    where k.provider = coalesce(config.reading_provider, config.provider)) then
    verdict := 'unavailable';
  elsif budget is not null and charged >= budget then
    verdict := 'rate_limited';
  elsif exists (select from private.assistant_jobs as j
      where j.user_id = start_assistant_job.user_id and j.status = 'running') then
    verdict := 'busy';
  elsif coalesce(cardinality(photo_ids), 0) not between 1 and 50
      or (select count(distinct p) from unnest(photo_ids) as p) <> cardinality(photo_ids)
      or array_position(photo_ids, null) is not null then
    verdict := 'bad_photos';
  elsif exists (select from unnest(photo_ids) as p
      where not exists (select from storage.objects as o
        where o.bucket_id = 'assistant-photos'
          and o.name = start_assistant_job.user_id::text || '/' || p::text)) then
    verdict := 'missing_photos';
  else
    verdict := 'started';
    insert into private.assistant_jobs (id, user_id, plan, configuration_id, instructions)
      values (start_assistant_job.job_id, start_assistant_job.user_id, entitled, config.id,
        start_assistant_job.instructions);
    foreach photo in array photo_ids loop
      place := place + 1;
      insert into private.assistant_job_photos (job_id, position, photo_id, message_id)
        values (start_assistant_job.job_id, place, photo,
          (select pgmq.send('assistant_photo_reads',
            jsonb_build_object('job_id', start_assistant_job.job_id, 'position', place))));
    end loop;
  end if;
  return query select verdict, entitled, budget, charged;
end;
$$;

drop function public.save_assistant_configuration(
  uuid, text, text, text, bigint, boolean, integer, text
);

-- Saves [plan]'s assistant configuration for [admin_id], after the assistant's check calls, and
-- makes it the plan's one draft, served to admins: the 'test' label, replacing any draft. A setting
-- left null keeps the draft's, or else the active one's, the three of the reading model as one.
-- Records it and returns the configuration's id; null, recording nothing, for a prompt version that
-- does not exist, a plan with no configuration to keep a setting from, a reading model named in
-- part, or a model that cannot run at its effort (`private.assistant_effort_fits`).
create function public.save_assistant_configuration(
  admin_id uuid, plan text, provider text, model text, prompt_version_id bigint default null,
  web_search boolean default null, max_searches integer default null,
  reasoning_effort text default null, reading_provider text default null,
  reading_model text default null, reading_effort text default null
) returns bigint
language plpgsql
security definer
set search_path = ''
as $$
declare
  kept private.assistant_configurations;
  added private.assistant_configurations;
  reads_apart boolean := save_assistant_configuration.reading_model is not null;
begin
  perform private.require_admin_id(save_assistant_configuration.admin_id);
  select c.* into kept from private.assistant_configuration_labels as l
    join private.assistant_configurations as c on c.id = l.configuration_id
    where l.plan = save_assistant_configuration.plan
    order by l.label = 'test' desc
    limit 1;
  if not exists (select from private.assistant_prompts as v
    where v.id = coalesce(save_assistant_configuration.prompt_version_id, kept.prompt_version_id))
    or (kept.id is null and (save_assistant_configuration.web_search is null
      or save_assistant_configuration.max_searches is null
      or save_assistant_configuration.reasoning_effort is null))
    or not private.assistant_effort_fits(save_assistant_configuration.provider,
      save_assistant_configuration.model,
      coalesce(save_assistant_configuration.reasoning_effort, kept.reasoning_effort))
    or num_nulls(save_assistant_configuration.reading_provider,
      save_assistant_configuration.reading_model,
      save_assistant_configuration.reading_effort) not in (0, 3)
    or (reads_apart and not private.assistant_effort_fits(
      save_assistant_configuration.reading_provider, save_assistant_configuration.reading_model,
      save_assistant_configuration.reading_effort))
  then
    return null;
  end if;
  insert into private.assistant_configurations (plan, provider, model, prompt_version_id,
    web_search, max_searches, reasoning_effort, reading_provider, reading_model, reading_effort,
    created_by)
  values (save_assistant_configuration.plan, save_assistant_configuration.provider,
    save_assistant_configuration.model,
    coalesce(save_assistant_configuration.prompt_version_id, kept.prompt_version_id),
    coalesce(save_assistant_configuration.web_search, kept.web_search),
    coalesce(save_assistant_configuration.max_searches, kept.max_searches),
    coalesce(save_assistant_configuration.reasoning_effort, kept.reasoning_effort),
    case when reads_apart then save_assistant_configuration.reading_provider
      else kept.reading_provider end,
    case when reads_apart then save_assistant_configuration.reading_model
      else kept.reading_model end,
    case when reads_apart then save_assistant_configuration.reading_effort
      else kept.reading_effort end,
    save_assistant_configuration.admin_id)
  returning * into added;
  insert into private.assistant_configuration_labels (plan, label, configuration_id, set_by)
    values (added.plan, 'test', added.id, save_assistant_configuration.admin_id)
    on conflict on constraint assistant_configuration_labels_pkey do update
      set configuration_id = excluded.configuration_id, set_by = excluded.set_by, set_at = now();
  perform private.audit_by(save_assistant_configuration.admin_id,
    'save_assistant_configuration', 'plan', added.plan, jsonb_build_object(
      'configuration_id', added.id, 'provider', added.provider, 'model', added.model,
      'prompt_version_id', added.prompt_version_id, 'web_search', added.web_search,
      'max_searches', added.max_searches, 'reasoning_effort', added.reasoning_effort,
      'reading_provider', added.reading_provider, 'reading_model', added.reading_model,
      'reading_effort', added.reading_effort));
  return added.id;
end;
$$;

revoke all on function public.save_assistant_configuration(
  uuid, text, text, text, bigint, boolean, integer, text, text, text, text
) from public, anon, authenticated;
grant execute on function public.save_assistant_configuration(
  uuid, text, text, text, bigint, boolean, integer, text, text, text, text
) to service_role;

-- Applies [plan]'s assistant draft to everyone: it becomes 'active' and the draft is cleared,
-- recorded with the configuration before: 'activated'; 'no_test' without a draft and 'no_key'
-- while the provider of either of its models has no key in Vault, recording nothing.
create or replace function public.admin_activate_assistant_configuration(plan text) returns text
language plpgsql
security definer
set search_path = ''
as $$
declare
  caller uuid := private.require_admin();
  draft private.assistant_configurations;
  before bigint;
begin
  perform pg_advisory_xact_lock(hashtextextended('private.assistant_configuration_labels', 8));
  select c.* into draft from private.assistant_configuration_labels as l
    join private.assistant_configurations as c on c.id = l.configuration_id
    where l.plan = admin_activate_assistant_configuration.plan and l.label = 'test';
  if not found then
    return 'no_test';
  end if;
  if not exists (select from private.provider_keys as k where k.provider = draft.provider)
    or not exists (select from private.provider_keys as k
      where k.provider = coalesce(draft.reading_provider, draft.provider)) then
    return 'no_key';
  end if;
  select l.configuration_id into before from private.assistant_configuration_labels as l
    where l.plan = draft.plan and l.label = 'active';
  insert into private.assistant_configuration_labels (plan, label, configuration_id, set_by)
    values (draft.plan, 'active', draft.id, caller)
    on conflict on constraint assistant_configuration_labels_pkey do update
      set configuration_id = excluded.configuration_id, set_by = excluded.set_by, set_at = now();
  delete from private.assistant_configuration_labels as l
    where l.plan = draft.plan and l.label = 'test';
  perform private.audit('activate_assistant_configuration', 'plan', draft.plan,
    jsonb_build_object('configuration_id', draft.id, 'configuration_before', before));
  return 'activated';
end;
$$;

-- Puts the five functions back as the migrations before made them and drops the columns.
create function private.revert_assistant_reading_model() returns void
language plpgsql
security definer
set search_path = ''
as $revert$
begin
  drop function public.save_assistant_configuration(
    uuid, text, text, text, bigint, boolean, integer, text, text, text, text);
  execute $body$
create or replace function private.keep_assistant_configuration() returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if tg_op = 'UPDATE' and new.id = old.id and new.plan = old.plan
    and new.provider = old.provider and new.model = old.model
    and new.prompt_version_id = old.prompt_version_id and new.web_search = old.web_search
    and new.max_searches = old.max_searches and new.reasoning_effort = old.reasoning_effort
    and new.created_at = old.created_at and new.created_by is null
  then
    return new;
  end if;
  raise exception 'assistant configurations are append-only' using errcode = '55000';
end;
$$;

create or replace function public.next_assistant_job_step()
returns table (
  outcome text, pending bigint, step_id bigint, job_id uuid, user_id uuid, photo_id uuid,
  photo_position integer, attempt integer, plan text, configuration_id bigint, provider text,
  model text, reasoning_effort text, instructions text
)
language plpgsql
security definer
set search_path = ''
as $$
declare
  message record;
  job private.assistant_jobs;
  photo private.assistant_job_photos;
  config private.assistant_configurations;
  budget bigint;
  step bigint;
begin
  loop
    select r.msg_id, r.message as body into message
      from pgmq.read('assistant_photo_reads', 150, 1) as r;
    if not found then
      return query select 'empty'::text,
        (select m.queue_length from pgmq.metrics('assistant_photo_reads') as m),
        null::bigint, null::uuid, null::uuid, null::uuid, null::integer, null::integer,
        null::text, null::bigint, null::text, null::text, null::text, null::text;
      return;
    end if;
    select j.* into job from private.assistant_jobs as j
      where j.id = (message.body ->> 'job_id')::uuid;
    if not found then
      perform pgmq.delete('assistant_photo_reads', message.msg_id);
      continue;
    end if;
    if not pg_try_advisory_xact_lock(hashtextextended(job.user_id::text, 7)) then
      perform pgmq.set_vt('assistant_photo_reads', message.msg_id, 5);
      continue;
    end if;
    select p.* into photo from private.assistant_job_photos as p
      where p.job_id = job.id and p.position = (message.body ->> 'position')::integer;
    if not found or photo.status <> 'queued' or photo.message_id <> message.msg_id
        or job.status <> 'running' then
      perform pgmq.delete('assistant_photo_reads', message.msg_id);
      continue;
    end if;
    if (select count(*) from private.assistant_job_steps as s
        where s.user_id = job.user_id and s.outcome is null
          and s.created_at > now() - interval '150 seconds') >= 3 then
      perform pgmq.set_vt('assistant_photo_reads', message.msg_id, 5);
      continue;
    end if;
    select b.daily_tokens into budget from private.assistant_token_budgets as b
      where b.plan = job.plan;
    if photo.attempts >= 3
        or (budget is not null and private.assistant_tokens_today(job.user_id) >= budget) then
      update private.assistant_job_photos as p
        set status = case when photo.attempts >= 3 then 'failed' else 'skipped' end,
          message_id = null
        where p.job_id = job.id and p.position = photo.position;
      perform pgmq.delete('assistant_photo_reads', message.msg_id);
      perform private.end_assistant_job_if_read(job.id);
      continue;
    end if;
    update private.assistant_job_photos as p set attempts = p.attempts + 1
      where p.job_id = job.id and p.position = photo.position;
    insert into private.assistant_job_steps (user_id, job_id, position, plan, configuration_id)
      values (job.user_id, job.id, photo.position, job.plan, job.configuration_id)
      returning assistant_job_steps.id into step;
    select c.* into config from private.assistant_configurations as c
      where c.id = job.configuration_id;
    return query select 'step'::text, null::bigint, step, job.id, job.user_id, photo.photo_id,
      photo.position, photo.attempts + 1, job.plan, config.id, config.provider, config.model,
      config.reasoning_effort, job.instructions;
    return;
  end loop;
end;
$$;

create or replace function public.start_assistant_job(
  user_id uuid, job_id uuid, photo_ids uuid[], instructions text
)
returns table (outcome text, plan text, token_budget bigint, tokens_used bigint)
language plpgsql
security definer
set search_path = ''
as $$
declare
  entitled text;
  admin boolean;
  config private.assistant_configurations;
  budget bigint;
  charged bigint;
  verdict text;
  photo uuid;
  place integer := 0;
begin
  perform pg_advisory_xact_lock(hashtextextended(start_assistant_job.user_id::text, 7));
  select e.plan into entitled from private.entitlement_of(start_assistant_job.user_id) as e;
  if not found then
    return;
  end if;
  admin := exists (
    select from private.admins as a where a.user_id = start_assistant_job.user_id);
  select c.* into config
  from private.assistant_configuration_labels as l
  join private.assistant_configurations as c on c.id = l.configuration_id
  where l.plan = entitled and (l.label = 'active' or (l.label = 'test' and admin))
  order by l.label = 'test' desc
  limit 1;
  if not found then
    return;
  end if;
  select b.daily_tokens into budget from private.assistant_token_budgets as b
    where b.plan = entitled;
  if not found then
    return;
  end if;
  charged := private.assistant_tokens_today(start_assistant_job.user_id);
  if not exists (select from private.provider_keys as k where k.provider = config.provider) then
    verdict := 'unavailable';
  elsif budget is not null and charged >= budget then
    verdict := 'rate_limited';
  elsif exists (select from private.assistant_jobs as j
      where j.user_id = start_assistant_job.user_id and j.status = 'running') then
    verdict := 'busy';
  elsif coalesce(cardinality(photo_ids), 0) not between 1 and 50
      or (select count(distinct p) from unnest(photo_ids) as p) <> cardinality(photo_ids)
      or array_position(photo_ids, null) is not null then
    verdict := 'bad_photos';
  elsif exists (select from unnest(photo_ids) as p
      where not exists (select from storage.objects as o
        where o.bucket_id = 'assistant-photos'
          and o.name = start_assistant_job.user_id::text || '/' || p::text)) then
    verdict := 'missing_photos';
  else
    verdict := 'started';
    insert into private.assistant_jobs (id, user_id, plan, configuration_id, instructions)
      values (start_assistant_job.job_id, start_assistant_job.user_id, entitled, config.id,
        start_assistant_job.instructions);
    foreach photo in array photo_ids loop
      place := place + 1;
      insert into private.assistant_job_photos (job_id, position, photo_id, message_id)
        values (start_assistant_job.job_id, place, photo,
          (select pgmq.send('assistant_photo_reads',
            jsonb_build_object('job_id', start_assistant_job.job_id, 'position', place))));
    end loop;
  end if;
  return query select verdict, entitled, budget, charged;
end;
$$;

create function public.save_assistant_configuration(
  admin_id uuid, plan text, provider text, model text, prompt_version_id bigint default null,
  web_search boolean default null, max_searches integer default null,
  reasoning_effort text default null
) returns bigint
language plpgsql
security definer
set search_path = ''
as $$
declare
  kept private.assistant_configurations;
  added private.assistant_configurations;
begin
  perform private.require_admin_id(save_assistant_configuration.admin_id);
  select c.* into kept from private.assistant_configuration_labels as l
    join private.assistant_configurations as c on c.id = l.configuration_id
    where l.plan = save_assistant_configuration.plan
    order by l.label = 'test' desc
    limit 1;
  if not exists (select from private.assistant_prompts as v
    where v.id = coalesce(save_assistant_configuration.prompt_version_id, kept.prompt_version_id))
    or (kept.id is null and (save_assistant_configuration.web_search is null
      or save_assistant_configuration.max_searches is null
      or save_assistant_configuration.reasoning_effort is null))
    or not private.assistant_effort_fits(save_assistant_configuration.provider,
      save_assistant_configuration.model,
      coalesce(save_assistant_configuration.reasoning_effort, kept.reasoning_effort))
  then
    return null;
  end if;
  insert into private.assistant_configurations (plan, provider, model, prompt_version_id,
    web_search, max_searches, reasoning_effort, created_by)
  values (save_assistant_configuration.plan, save_assistant_configuration.provider,
    save_assistant_configuration.model,
    coalesce(save_assistant_configuration.prompt_version_id, kept.prompt_version_id),
    coalesce(save_assistant_configuration.web_search, kept.web_search),
    coalesce(save_assistant_configuration.max_searches, kept.max_searches),
    coalesce(save_assistant_configuration.reasoning_effort, kept.reasoning_effort),
    save_assistant_configuration.admin_id)
  returning * into added;
  insert into private.assistant_configuration_labels (plan, label, configuration_id, set_by)
    values (added.plan, 'test', added.id, save_assistant_configuration.admin_id)
    on conflict on constraint assistant_configuration_labels_pkey do update
      set configuration_id = excluded.configuration_id, set_by = excluded.set_by, set_at = now();
  perform private.audit_by(save_assistant_configuration.admin_id,
    'save_assistant_configuration', 'plan', added.plan, jsonb_build_object(
      'configuration_id', added.id, 'provider', added.provider, 'model', added.model,
      'prompt_version_id', added.prompt_version_id, 'web_search', added.web_search,
      'max_searches', added.max_searches, 'reasoning_effort', added.reasoning_effort));
  return added.id;
end;
$$;

create or replace function public.admin_activate_assistant_configuration(plan text) returns text
language plpgsql
security definer
set search_path = ''
as $$
declare
  caller uuid := private.require_admin();
  draft private.assistant_configurations;
  before bigint;
begin
  perform pg_advisory_xact_lock(hashtextextended('private.assistant_configuration_labels', 8));
  select c.* into draft from private.assistant_configuration_labels as l
    join private.assistant_configurations as c on c.id = l.configuration_id
    where l.plan = admin_activate_assistant_configuration.plan and l.label = 'test';
  if not found then
    return 'no_test';
  end if;
  if not exists (select from private.provider_keys as k where k.provider = draft.provider) then
    return 'no_key';
  end if;
  select l.configuration_id into before from private.assistant_configuration_labels as l
    where l.plan = draft.plan and l.label = 'active';
  insert into private.assistant_configuration_labels (plan, label, configuration_id, set_by)
    values (draft.plan, 'active', draft.id, caller)
    on conflict on constraint assistant_configuration_labels_pkey do update
      set configuration_id = excluded.configuration_id, set_by = excluded.set_by, set_at = now();
  delete from private.assistant_configuration_labels as l
    where l.plan = draft.plan and l.label = 'test';
  perform private.audit('activate_assistant_configuration', 'plan', draft.plan,
    jsonb_build_object('configuration_id', draft.id, 'configuration_before', before));
  return 'activated';
end;
$$;
  $body$;
  revoke all on function public.save_assistant_configuration(
    uuid, text, text, text, bigint, boolean, integer, text)
    from public, anon, authenticated;
  grant execute on function public.save_assistant_configuration(
    uuid, text, text, text, bigint, boolean, integer, text)
    to service_role;
  alter table private.assistant_configurations
    drop constraint assistant_configurations_reading_check,
    drop column reading_provider,
    drop column reading_model,
    drop column reading_effort;
end;
$revert$;

revoke all on function private.revert_assistant_reading_model()
  from public, anon, authenticated, service_role;
