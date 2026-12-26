-- The roles hold what supabase/restore/privileges.sql lists, the list a restore is checked against,
-- and an object a migration creates grants anon and authenticated nothing.
begin;
select plan(6);

do $$ begin execute current_setting('knowno.privileges'); end $$;

select is_empty(
  'select * from privilege_differences',
  'public holds the privileges supabase/restore/privileges.sql lists');

select is_empty(
  $$select object, role from held_privileges
    where object like 'function %' and role in ('anon', 'PUBLIC')$$,
  'neither anon nor PUBLIC executes a function of public');

create table public.privileges_probe (id int);
create function public.privileges_probe() returns int language sql as 'select 1';

select is_empty(
  $$select object, role from held_privileges
    where object = 'table privileges_probe' and role in ('anon', 'authenticated')$$,
  'a new table grants anon and authenticated nothing');

select isnt_empty(
  $$select from held_privileges where object = 'table privileges_probe' and role = 'service_role'$$,
  'control: the list sees the new table');

select results_eq(
  $$select role from held_privileges
    where object = 'function privileges_probe()' and role in ('anon', 'authenticated', 'PUBLIC')
    order by 1$$,
  array['PUBLIC'],
  'a new function is left to PUBLIC alone, which its migration revokes');

select isnt_empty(
  $$select * from privilege_differences where difference = 'unlisted'$$,
  'an object the list does not name is a difference');

select * from finish();
rollback;
