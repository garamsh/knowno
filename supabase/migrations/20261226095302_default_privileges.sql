-- An object a later migration creates in public grants anon and authenticated nothing: the
-- migration grants what its callers need, and supabase/restore/privileges.sql lists it.
alter default privileges in schema public revoke all on tables from anon, authenticated;
alter default privileges in schema public revoke all on sequences from anon, authenticated;
alter default privileges in schema public revoke all on functions from anon, authenticated;
