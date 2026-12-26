-- Fills Vault on a restored database, after post-restore.sql and before activate-cron.sql:
-- docs/architecture/server.md, "Restore into another Postgres". It is one transaction and safe
-- to run again. Secret values reach the server as bind parameters, so no statement text holds one.
\set ON_ERROR_STOP on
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
select pg_temp.put_provider_key($1, $2) \bind openrouter :openrouter_api_key \g
select pg_temp.put_secret($1, $2) \bind review_sign_in_email :review_sign_in_email \g
select pg_temp.put_secret($1, $2) \bind review_sign_in_code :review_sign_in_code \g
select pg_temp.put_secret($1, $2) \bind assistant_service_role_key :service_role_key \g
select pg_temp.put_secret($1, $2) \bind project_url :project_url \g

-- No Anthropic key is filled: an anthropic row whose secret Vault does not hold is deleted.
delete from private.provider_keys as k
  where k.provider = 'anthropic' and k.secret_id not in (select id from vault.secrets);

do $$
declare
  missing int;
begin
  select count(*) into missing
    from (select secret_id from private.provider_keys
      union all select secret_id from private.store_secrets) as k
    where k.secret_id not in (select id from vault.secrets);
  if missing > 0 then
    raise exception '% provider or store keys have no Vault secret; nothing was committed', missing;
  end if;
end;
$$;

commit;
select name from vault.secrets order by name;
