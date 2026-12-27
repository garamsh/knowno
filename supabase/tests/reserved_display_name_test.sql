-- The service's own name as a display name: a signed-in user cannot take it by an insert, an update
-- or an upsert, however it is written; a name that only begins like it passes; a user who already
-- holds it keeps it; and a write with no user behind it gives it.
begin;
select plan(13);

insert into auth.users (id, email) values
  ('00000000-0000-4000-8000-00000000000a', 'a@example.com'),
  ('00000000-0000-4000-8000-00000000000b', 'b@example.com'),
  ('00000000-0000-4000-8000-00000000000c', 'c@example.com');

select is_empty(
  $$select name from unnest(array[
      '알아몰라', 'knowno', 'KnowNo', '알아 몰라', '알.아_몰-라', '★알아몰라★', 'ｋｎｏｗｎｏ', 'Ⓚnowno', '𝐊nowno',
      E'알아\u200B몰라', E'알\u3164아몰라', E'알아\uFFA0몰라', E'알아몰라\u115F', E'알아\u2060몰라\uFE0F',
      normalize('알아몰라', nfd), E'\u110B\u200B\u1161\u11AF아몰라',
      '알아몰라 공식', '알아몰라운영자', '알아몰라 운영팀', '알아몰라 관리자', '알아몰라 고객센터',
      'knowno official', 'Knowno_Admin', 'KNOWNO TEAM', '알아몰라 official', 'knowno 공식',
      '알아몰라 공식 운영팀', '공식 알아몰라', 'official knowno', '[운영자] 알아몰라',
      '공식 knowno 고객센터', '알아몰라 팀', '알아몰라 운영', '알아몰라 계정', '알아몰라 공식계정', '알아몰라 고객지원',
      '알아몰라 지원팀', '알아몰라 직원', '관리 알아몰라', '알아몰라1', '알아몰라 2026', '알아몰라 공식2', '알아몰라 10팀',
      'knowno support', 'support knowno', 'Knowno Staff 3', 'knowno help', 'team knowno 01',
      'kn0wn0', 'knowno 0fficial', 'knowno supp0rt', 'ḱńöẅñô', 'k̇n̈o̊ẇn̄ǫ', E'k\u0345nowno',
      'кноԝпо', 'КИОШНО', 'ҡnөѡnо', 'ӄnоwnо', 'knowno аԁміп', 'knowno һеӏр', 'knowno ѕtаff',
      'knowno тeаm', 'knowno оffісіаl', 'κηοωησ', 'ΚΝΟΩΝΟ', 'knowno τεαμ', 'knowno offiςial',
      'knowno ѕυρροrτ', 'knowno officιαl', 'ᴋɴᴏᴡɴᴏ', 'ᴋɴᴏᴡɴᴏ ᴏꜰꜰɪᴄɪᴀʟ', 'knowno ꜱᴜᴘᴘᴏʀᴛ', 'knowno ᴛᴇᴀᴍ',
      'knowno ᴀᴅᴍɪɴ', 'knowno ʜᴇʟᴘ', 'ƙŋøwɲɵ', 'kn〇wn⓿', 'knowno ađmın', 'knowno ħełp', 'knowno ŧeam',
      'knowno staƒf', '알아몰라 운영진', '알아몰라 대표', '알아몰라 본사', '알아몰라 개발자', '알아몰라 서비스', '알아몰라 앱',
      'knowno ceo', 'knowno app', 'knowno service', 'knowno korea', 'the knowno', 'the knowno team', 'The 알아몰라',
      'knowno ce0', 'knowno k0rea', 'knowno ꜱᴇʀᴠɪᴄᴇ', 'knօwnօ', 'ĸnowno', 'ꓗꓠꓳꓪꓠꓳ', 'knovvno', 'KNOVVNO',
      '🅺🅽🅾🆆🅽🅾', '🅚🅝🅞🅦🅝🅞', '🇰🇳🇴🇼🇳🇴']) as t (name)
    where not private.reserved_display_name(name)$$,
  'the name is the service''s however it is spaced, marked, cased, composed or drawn, with a role before or after it, numbers after it, or neither');
select is_empty(
  $$select name from unnest(array[
      '알아몰라요', '나는알아몰라', '비공식 알아몰라', '알아', '몰라', '알아몰라 팬', '알아몰라공식적',
      '알아몰라팀장', '알아몰라팀원', 'knowno님', '운영', '대표', '알아몰라 대표님', '알아몰라 앱으로', 'knowno the', 'theknow',
      'knowno apple', 'knowno korean', 'knovno', '알아몰라 지원이', '알아몰라 1반', '2026 알아몰라', '알아볼라', '알아몰라 공식 팬클럽', '아몰라', '운영팀', '지원', '공식', 'admin', 'team',
      'knownothing', 'knownoteams', 'knowno helper', 'knowno stafford', 'kn1wn1', 'knwn', 'support', 'к', 'Κώστας', 'Иван',
      '각하', '값진 하루', '1234', 'iknowno', 'know', 'no', '가람', '★★']) as t (name)
    where private.reserved_display_name(name)$$,
  'a name that only holds it, or a role alone, is a user''s to take');

-- C took the name before it was reserved: written with the triggers off, as the row stood then.
alter table public.profiles disable trigger user;
insert into public.profiles (user_id, display_name)
  values ('00000000-0000-4000-8000-00000000000c', '알아몰라');
alter table public.profiles enable trigger user;

set local role authenticated;
set local request.jwt.claims to '{"sub":"00000000-0000-4000-8000-00000000000a","role":"authenticated"}';

select throws_ok(
  $$insert into public.profiles (display_name) values ('알아 몰라')$$,
  '23514', 'reserved_display_name', 'a user cannot insert the name');
select throws_ok(
  $$insert into public.profiles (display_name) values ('Knowno')
    on conflict (user_id) do update set display_name = excluded.display_name$$,
  '23514', 'reserved_display_name', 'nor by the upsert the clients send, with no row yet');
select lives_ok(
  $$insert into public.profiles (display_name) values ('알아몰라요')
    on conflict (user_id) do update set display_name = excluded.display_name$$,
  'the same upsert stores a name that only begins like it');
select throws_ok(
  $$insert into public.profiles (display_name) values ('알아몰라 공식')
    on conflict (user_id) do update set display_name = excluded.display_name$$,
  '23514', 'reserved_display_name', 'nor by that upsert over a row');
select throws_ok(
  $$update public.profiles set display_name = '알아몰라'
    where user_id = '00000000-0000-4000-8000-00000000000a'$$,
  '23514', 'reserved_display_name', 'nor by an update');
select results_eq(
  $$select display_name from public.profiles
    where user_id = '00000000-0000-4000-8000-00000000000a'$$,
  $$values ('알아몰라요')$$, 'and a refused change leaves the name as it was');

set local request.jwt.claims to '{"sub":"00000000-0000-4000-8000-00000000000c","role":"authenticated"}';
select lives_ok(
  $$insert into public.profiles (display_name) values ('알아몰라')
    on conflict (user_id) do update set display_name = excluded.display_name$$,
  'a user who already holds the name may send it again');
select throws_ok(
  $$update public.profiles set display_name = '알아몰라 공식'
    where user_id = '00000000-0000-4000-8000-00000000000c'$$,
  '23514', 'reserved_display_name', 'but not change it to another reserved one');

reset role;
set local request.jwt.claims to '';
select lives_ok(
  $$update public.profiles set created_at = now() - interval '1 day'
    where user_id = '00000000-0000-4000-8000-00000000000c'$$,
  'another column of that row still changes');

set local role service_role;
set local request.jwt.claims to '{"role":"service_role"}';
select lives_ok(
  $$insert into public.profiles (user_id, display_name)
    values ('00000000-0000-4000-8000-00000000000b', '알아몰라')$$,
  'the service role gives the name to an account');
reset role;
select ok(
  not has_function_privilege('authenticated', 'private.reserved_display_name(text)', 'execute')
  and not has_function_privilege('authenticated', 'private.refuse_reserved_display_name()', 'execute')
  and not has_function_privilege('service_role', 'private.reserved_display_name(text)', 'execute')
  and not has_function_privilege('service_role', 'private.refuse_reserved_display_name()', 'execute'),
  'no role of the API runs either function');

select * from finish();
rollback;
