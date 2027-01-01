-- Run once on a database restored from a dump of the project (roles.sql, schema.sql, data.sql),
-- before anything serves it: docs/architecture/server.md, "Restore into another Postgres".
-- It is one transaction and safe to run again. The policies, queue, jobs and trigger below are copied
-- from supabase/migrations/; scripts/dump-counts_test.ts fails where a copy differs.
-- It needs no secret: fill-vault.sql fills Vault after it.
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

-- The trigger on auth.users, which a dump leaves out with the rest of `auth`.
drop trigger if exists forget_audit_email on auth.users;
create trigger forget_audit_email before delete on auth.users
  for each row execute function private.forget_audit_email();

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
select cron.schedule('purge-photo-marks', '15 * * * *', 'select private.purge_photo_marks()');
select cron.schedule('count-deck-users', '7 * * * *', 'select private.count_deck_users()');
select cron.schedule('purge-payment-records', '20 18 * * *',
  'select private.purge_payment_records()');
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

-- The postgres role's default privileges in public, as the migrations leave them.
alter default privileges in schema public revoke all on tables from anon, authenticated;
alter default privileges in schema public revoke all on sequences from anon, authenticated;
alter default privileges in schema public revoke all on functions from anon, authenticated;

-- What the roles hold, against what the migrations leave them.
\ir privileges.sql

-- The checks. Every public, private and legal table is compared, one the dump has no row of with 0.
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
        where schemaname in ('public', 'private', 'legal')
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
    select * from privilege_differences order by 2, 3
  loop
    raise info 'privilege %: % % %', target.difference, target.object, target.role,
      target.privileges;
  end loop;

  for target in
    select 'storage.objects policies' as name, 9 as rows, count(*) as found from pg_policies
      where schemaname = 'storage' and tablename = 'objects'
    union all select 'inactive cron jobs', 9, count(*) from cron.job where not active
    union all select 'cron jobs', 9, count(*) from cron.job
    union all select 'auth.users trigger', 1, count(*) from pg_trigger
      where tgrelid = 'auth.users'::regclass and tgname = 'forget_audit_email'
    union all select 'photo queue', 1, count(*) from pgmq.list_queues()
      where queue_name = 'assistant_photo_reads'
    union all select 'migrations not marked', 0, count(*) from restored_migrations as r
      where r.version not in (select version from supabase_migrations.schema_migrations)
    union all select 'privilege differences', 0, count(*) from privilege_differences
    union all select 'default grants to anon or authenticated', 0, count(*)
      from pg_default_acl as d, aclexplode(d.defaclacl) as a
      where d.defaclnamespace = 'public'::regnamespace
        and a.grantee in ('anon'::regrole, 'authenticated'::regrole)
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
