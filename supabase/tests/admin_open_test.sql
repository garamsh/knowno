-- Features a plan's terms or a day hold closed are open to an admin (ADR 0358): refining, reading a
-- photo again, picking a PDF and reporting a made card, each for an admin, a 스페셜 user who is no
-- admin, a Pro user, a Free user and a caller signed out.
begin;
select plan(41);

-- A is an admin, S is on 스페셜 and no admin, P is on Pro, F on Free.
insert into auth.users (id, email, created_at) values
  ('00000000-0000-4000-8000-00000000000a', 'admin@example.com', now() - interval '90 days'),
  ('00000000-0000-4000-8000-00000000000b', 's@example.com', now() - interval '90 days'),
  ('00000000-0000-4000-8000-00000000000c', 'p@example.com', now() - interval '90 days'),
  ('00000000-0000-4000-8000-00000000000d', 'f@example.com', now() - interval '90 days');
insert into private.admins (user_id) values ('00000000-0000-4000-8000-00000000000a');
insert into private.user_plans (user_id, plan, version_id) values
  ('00000000-0000-4000-8000-00000000000b', 'special', (private.plan_version_at('special', now())).id),
  ('00000000-0000-4000-8000-00000000000c', 'pro', (private.plan_version_at('pro', now())).id);
insert into private.provider_keys (provider, secret_id, last_four)
  values ('openrouter', vault.create_secret('sk-or-test-key-0000'), '0000');
delete from private.assistant_configuration_labels where label = 'test';
delete from private.ai_configuration_labels where label = 'test';
with c as (
  insert into private.ai_configurations (plan, provider, model, prompt_version_id)
  select p, 'openrouter', 'vendor/reads', 1 from unnest(array['free', 'pro', 'special']) as p
  returning id, plan
)
update private.ai_configuration_labels as l set configuration_id = c.id
  from c where l.plan = c.plan and l.label = 'active';
-- now() stands still in a transaction, so the day is put ahead of it.
update private.triage_settings set card_reports_from = now() + interval '1 day';

select results_eq(
  $$select (select bool_or(open or notes) from private.refinement_terms),
    (select bool_or(open) from private.reread_terms),
    (select bool_or(pdf_open) from private.photo_terms)$$,
  $$values (false, false, false)$$, 'setup: every plan''s terms are closed');

create function pg_temp.id_of(who text) returns uuid language sql immutable as $$
  select ('00000000-0000-4000-8000-00000000000' || who)::uuid;
$$;

-- What [query] answers [who], signed in.
create function pg_temp.as_user(who text, query text) returns text language plpgsql as $$
declare
  answer text;
begin
  perform set_config('role', 'authenticated', true);
  perform set_config('request.jwt.claims',
    jsonb_build_object('sub', pg_temp.id_of(who), 'role', 'authenticated')::text, true);
  execute query into answer;
  perform set_config('role', 'none', true);
  return answer;
end;
$$;

-- A photo of [who] that made cards, marked as the function marks it: its set.
create temp table photos (who text primary key, usage_id bigint, id uuid);
create function pg_temp.photo(who text) returns void language plpgsql as $$
declare
  usage bigint;
begin
  insert into public.extraction_usage (user_id) values (pg_temp.id_of(who)) returning id into usage;
  insert into private.extraction_calls (usage_id, plan, provider, model, prompt_version_id)
    values (usage, 'free', 'openrouter', 'vendor/model', 1);
  perform public.finish_extraction(usage, 'ok', 1, 1000, 5, 0, '{}'::text[]);
  perform public.mark_photo(usage, decode(repeat('aa', 32), 'hex'));
  insert into photos values (photo.who, usage, public.open_card_set(usage));
end;
$$;
select pg_temp.photo(w) from unnest(array['a', 'b', 'c', 'd']) as w;

-- What the function gets for beginning a refinement of [who]'s set, or of a note's cards, and a
-- read of its photo again, as service_role. A message begun is ended, so none holds the next back.
create function pg_temp.refine(who text, note boolean default false) returns text
language plpgsql as $$
declare
  answer record;
begin
  perform set_config('role', 'service_role', true);
  select b.verdict, b.message_id into answer from public.begin_refinement(pg_temp.id_of(who),
    case when not note then array[(select p.id from photos as p where p.who = refine.who)] end,
    false) as b;
  if answer.verdict = 'started' then
    perform public.finish_refinement(answer.message_id, false, 'ok', 1, 100, 20, 0, 900, 0, 0);
  end if;
  perform set_config('role', 'none', true);
  return answer.verdict;
end;
$$;

create function pg_temp.reread(who text) returns text language plpgsql as $$
declare
  answered text;
begin
  perform set_config('role', 'service_role', true);
  select b.verdict into answered from public.begin_reread(pg_temp.id_of(who),
    (select p.id from photos as p where p.who = reread.who), decode(repeat('aa', 32), 'hex')) as b;
  perform set_config('role', 'none', true);
  return answered;
end;
$$;
grant select on photos to public;
grant execute on function pg_temp.id_of(text) to public;

create function pg_temp.refinement_allowance(who text) returns text language sql as $$
  select pg_temp.as_user(who,
    'select format(''%s %s'', open, notes) from public.refinement_allowance()');
$$;
create function pg_temp.reread_allowance(who text) returns text language sql as $$
  select pg_temp.as_user(who, format(
    'select format(''%%s %%s'', open, cardinality(available)) from public.reread_allowance(array[%L::uuid])',
    (select p.id from photos as p where p.who = reread_allowance.who)));
$$;
create function pg_temp.pdf_open(who text) returns text language sql as $$
  select pg_temp.as_user(who, 'select pdf_open::text from public.extraction_allowance()');
$$;
create function pg_temp.report(who text) returns text language sql as $$
  select format('select pg_temp.as_user(%L, %L)', who,
    $q$insert into public.card_reports (reason, front, back) values ('other', '[]', '[]') returning 'taken'$q$);
$$;

-- The admin.

select is(pg_temp.refinement_allowance('a'), 't t', 'an admin is told refining is open, a note''s too');
select is(pg_temp.refine('a'), 'started', 'an admin refines a set');
select is(pg_temp.refine('a', true), 'started', 'and a note''s cards');
select is((select count(*) from private.photo_marks as m join photos as p using (usage_id)
    where p.who = 'a'), 1::bigint, 'an admin''s photo is marked for reading again');
select is(pg_temp.reread_allowance('a'), 't 1', 'an admin is told the photo may be read again');
select is(pg_temp.reread('a'), 'started', 'and it is read again');
select is(pg_temp.pdf_open('a'), 'true', 'an admin picks a PDF');
select lives_ok(pg_temp.report('a'), 'an admin reports a made card before the day');

-- A 스페셜 user who is no admin, then Pro, then Free.

select is((select count(*) from private.photo_marks as m join photos as p using (usage_id)
    where p.who <> 'a'), 0::bigint, 'no other user''s photo is marked');

create function pg_temp.closed_to(who text, label text) returns setof text language plpgsql as $$
begin
  return next is(pg_temp.refinement_allowance(who), 'f f', label || ' is told refining is closed');
  return next is(pg_temp.refine(who), 'not_open', label || ' refines no set');
  return next is(pg_temp.refine(who, true), 'not_open', label || ' refines no note');
  return next is(pg_temp.reread_allowance(who), 'f 0', label || ' is told reading again is closed');
  return next is(pg_temp.reread(who), 'not_open', label || ' reads no photo again');
  return next is(pg_temp.pdf_open(who), 'false', label || ' picks no PDF');
  return next throws_ok(pg_temp.report(who), '55000', null,
    label || ' reports no made card before the day');
end;
$$;
select pg_temp.closed_to('b', 'a 스페셜 user');
select pg_temp.closed_to('c', 'a Pro user');
select pg_temp.closed_to('d', 'a Free user');

-- Signed out.

set local role anon;
set local request.jwt.claims to '{"role":"anon"}';
select throws_ok($$select * from public.refinement_allowance()$$, '42501', null,
  'signed out, no refinement allowance');
select throws_ok($$select * from public.begin_refinement(gen_random_uuid(), null, false)$$, '42501',
  null, 'no refinement begun');
select throws_ok($$select * from public.reread_allowance('{}')$$, '42501', null,
  'no allowance to read again');
select throws_ok($$select * from public.begin_reread(gen_random_uuid(), gen_random_uuid(), ''::bytea)$$,
  '42501', null, 'no read begun');
select throws_ok($$select * from public.extraction_allowance()$$, '42501', null, 'no PDF');
select throws_ok(
  $$insert into public.card_reports (reason, front, back) values ('other', '[]', '[]')$$,
  '42501', null, 'and no card report');
reset role;

-- The judgement is the functions' alone, and follows the role.

select ok(not has_function_privilege(r, 'private.feature_open(uuid, boolean)', 'execute'),
  r || ' cannot execute the judgement')
from unnest(array['anon', 'authenticated', 'service_role']) as r;
delete from private.admins;
select is(private.feature_open(pg_temp.id_of('a'), false), false,
  'an admin whose role is taken is answered as their plan says');

select * from finish();
rollback;
