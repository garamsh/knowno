-- Run once on the target of a restore, as supabase_admin, before schema.sql is loaded:
-- docs/architecture/server.md, "Restore into another Postgres". It is safe to run again.
-- Revokes the default privileges in public of anon, authenticated and service_role.
\set ON_ERROR_STOP on
begin;
alter default privileges for role postgres, supabase_admin in schema public
  revoke all on tables from anon, authenticated, service_role;
alter default privileges for role postgres, supabase_admin in schema public
  revoke all on sequences from anon, authenticated, service_role;
alter default privileges for role postgres, supabase_admin in schema public
  revoke all on functions from anon, authenticated, service_role;
commit;
