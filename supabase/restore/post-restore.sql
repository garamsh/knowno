-- Run once on a database restored from a dump of the project (roles.sql, schema.sql, data.sql),
-- before anything serves it: docs/architecture/server.md, "Restore into another Postgres".
-- It is one transaction and safe to run again. The policies, queue and jobs below are copied
-- from supabase/migrations/; scripts/dump-counts_test.ts fails where a copy differs.
-- Secret values reach the server as bind parameters, so no statement text holds one.
\set ON_ERROR_STOP on
\if :{?migrations}
\else
  \warn missing psql variable migrations
  select 1 / 0;
\endif
\if :{?counts}
\else
  \warn missing psql variable counts
  select 1 / 0;
\endif
\if :{?anthropic_api_key}
\else
  \warn missing psql variable anthropic_api_key
  select 1 / 0;
\endif
\if :{?openrouter_api_key}
\else
  \warn missing psql variable openrouter_api_key
  select 1 / 0;
\endif
\if :{?review_sign_in_email}
\else
  \warn missing psql variable review_sign_in_email
  select 1 / 0;
\endif
\if :{?review_sign_in_code}
\else
  \warn missing psql variable review_sign_in_code
  select 1 / 0;
\endif
\if :{?service_role_key}
\else
  \warn missing psql variable service_role_key
  select 1 / 0;
\endif
\if :{?project_url}
\else
  \warn missing psql variable project_url
  select 1 / 0;
\endif

begin;

-- Storage policies.
drop policy if exists media_objects_insert on storage.objects;
create policy media_objects_insert on storage.objects for insert to authenticated
  with check (
    bucket_id = 'media'
    and exists (
      select 1 from public.media as m
      where m.user_id = (select auth.uid()) and objects.name = m.user_id::text || '/' || m.id::text
    )
  );
drop policy if exists media_objects_select on storage.objects;
create policy media_objects_select on storage.objects for select to authenticated
  using (
    bucket_id = 'media'
    and (
      (storage.foldername(name))[1] = (select auth.uid())::text
      or exists (
        select 1 from public.decks as d
        where d.user_id::text = (storage.foldername(objects.name))[1]
          and d.image_media_id::text = storage.filename(objects.name)
          and d.visibility = 'public' and not d.hidden and d.deleted_at is null
      )
    )
  );
drop policy if exists media_objects_not_suspended_insert on storage.objects;
create policy media_objects_not_suspended_insert on storage.objects as restrictive
  for insert to authenticated
  with check (bucket_id <> 'media' or not (select public.is_suspended()));
drop policy if exists media_objects_delete on storage.objects;
create policy media_objects_delete on storage.objects for delete to authenticated
  using (
    bucket_id = 'media'
    and (storage.foldername(name))[1] = (select auth.uid())::text
  );
drop policy if exists media_objects_select_public_card on storage.objects;
create policy media_objects_select_public_card on storage.objects for select to authenticated
  using (
    bucket_id = 'media'
    and public.media_in_public_card((storage.foldername(name))[1], storage.filename(name))
  );
drop policy if exists assistant_photos_insert on storage.objects;
create policy assistant_photos_insert on storage.objects for insert to authenticated
  with check (
    bucket_id = 'assistant-photos'
    and name ~ '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}/[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'
    and (storage.foldername(name))[1] = (select auth.uid())::text
  );
drop policy if exists assistant_photos_select on storage.objects;
create policy assistant_photos_select on storage.objects for select to authenticated
  using (
    bucket_id = 'assistant-photos'
    and (storage.foldername(name))[1] = (select auth.uid())::text
  );
drop policy if exists assistant_photos_delete on storage.objects;
create policy assistant_photos_delete on storage.objects for delete to authenticated
  using (
    bucket_id = 'assistant-photos'
    and (storage.foldername(name))[1] = (select auth.uid())::text
  );
drop policy if exists assistant_photos_not_suspended_insert on storage.objects;
create policy assistant_photos_not_suspended_insert on storage.objects as restrictive
  for insert to authenticated
  with check (bucket_id <> 'assistant-photos' or not (select public.is_suspended()));

-- The photo queue.
select pgmq.create('assistant_photo_reads');

-- The cron jobs, inactive until activate-cron.sql.
select cron.schedule('purge-tombstones', '0 18 * * *', 'select private.purge_tombstones()');
select cron.schedule('purge-assistant-jobs', '30 18 * * *',
  'select private.purge_assistant_jobs()');
select cron.schedule('sweep-assistant-jobs', '* * * * *', 'select private.sweep_assistant_jobs()');
select cron.schedule('sweep-assistant-unread-photos', '45 18 * * *',
  'select private.sweep_assistant_unread_photos()');
select cron.schedule('sweep-deck-screening', '* * * * *', 'select private.sweep_deck_screening()');
select cron.schedule('sweep-report-triage', '*/5 * * * *', 'select private.sweep_report_triage()');
select cron.alter_job(j.jobid, active := false) from cron.job as j;

-- The migration history, so that a later push applies only what is new.
create schema if not exists supabase_migrations;
create table if not exists supabase_migrations.schema_migrations (
  version text not null primary key,
  statements text[],
  name text
);
create temporary table restored_migrations on commit drop as
  select split_part(f, '_', 1) as version, regexp_replace(f, '^[0-9]+_|\.sql$', '', 'g') as name
  from regexp_split_to_table(btrim(:'migrations', E' \n'), '[\s,]+') as f;
insert into supabase_migrations.schema_migrations (version, name)
  select r.version, r.name from restored_migrations as r
  on conflict (version) do nothing;

-- The Vault secrets.
create function pg_temp.put_secret(secret_name text, value text) returns void
language plpgsql as $$
declare
  existing uuid;
begin
  if coalesce(value, '') = '' then
    raise exception 'empty value for %', secret_name;
  end if;
  select s.id into existing from vault.secrets as s where s.name = secret_name;
  if found then
    perform vault.update_secret(existing, value);
  else
    perform vault.create_secret(value, secret_name);
  end if;
end;
$$;
create function pg_temp.put_provider_key(provider_name text, key text) returns void
language plpgsql as $$
begin
  perform pg_temp.put_secret('knowno_provider_key_' || provider_name, key);
  update private.provider_keys as k
    set secret_id = s.id, last_four = right(key, 4)
    from vault.secrets as s
    where k.provider = provider_name and s.name = 'knowno_provider_key_' || provider_name;
  if not found then
    raise exception 'private.provider_keys has no % row', provider_name;
  end if;
end;
$$;
select pg_temp.put_provider_key($1, $2) \bind anthropic :anthropic_api_key \g
select pg_temp.put_provider_key($1, $2) \bind openrouter :openrouter_api_key \g
select pg_temp.put_secret($1, $2) \bind review_sign_in_email :review_sign_in_email \g
select pg_temp.put_secret($1, $2) \bind review_sign_in_code :review_sign_in_code \g
select pg_temp.put_secret($1, $2) \bind assistant_service_role_key :service_role_key \g
select pg_temp.put_secret($1, $2) \bind project_url :project_url \g

-- The checks. Every public and private table is compared, one the dump has no row of with 0.
create temporary table expected_counts on commit drop as
  select split_part(c, '=', 1) as name, split_part(c, '=', 2)::bigint as rows
  from regexp_split_to_table(btrim(:'counts', E' \n'), '[\s,]+') as c;

do $$
declare
  target record;
  found_rows bigint;
  wrong int := 0;
begin
  for target in
    select n.name, coalesce(e.rows, 0) as rows
    from (
      select schemaname || '.' || tablename as name from pg_tables
        where schemaname in ('public', 'private')
      union select name from expected_counts
      union select unnest(array['auth.users', 'auth.identities', 'auth.oauth_clients',
        'storage.buckets', 'storage.objects'])
    ) as n
    left join expected_counts as e using (name)
    order by 1
  loop
    execute format('select count(*) from %I.%I', split_part(target.name, '.', 1),
      split_part(target.name, '.', 2)) into found_rows;
    raise info '% expected % found %', target.name, target.rows, found_rows;
    if found_rows <> target.rows then
      wrong := wrong + 1;
    end if;
  end loop;

  for target in
    select 'storage.objects policies' as name, 9 as rows, count(*) as found from pg_policies
      where schemaname = 'storage' and tablename = 'objects'
    union all select 'inactive cron jobs', 6, count(*) from cron.job where not active
    union all select 'cron jobs', 6, count(*) from cron.job
    union all select 'photo queue', 1, count(*) from pgmq.list_queues()
      where queue_name = 'assistant_photo_reads'
    union all select 'migrations not marked', 0, count(*) from restored_migrations as r
      where r.version not in (select version from supabase_migrations.schema_migrations)
    union all select 'provider or store keys without a Vault secret', 0, count(*)
      from (select secret_id from private.provider_keys
        union all select secret_id from private.store_secrets) as k
      where k.secret_id not in (select id from vault.secrets)
  loop
    raise info '% expected % found %', target.name, target.rows, target.found;
    if target.found <> target.rows then
      wrong := wrong + 1;
    end if;
  end loop;

  if wrong > 0 then
    raise exception '% checks failed; nothing was committed', wrong;
  end if;
end;
$$;

commit;
