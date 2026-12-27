-- The day's charge of 말랑이 counts an input token read from the provider's prompt cache as a tenth
-- (ADR 0305, #1028): what a conversation sends again costs a tenth of what it cost at first, and
-- counted whole it spent a day's budget in a few messages of a chat over many photos.
--
-- Replaces `private.assistant_tokens_today`, which `begin_assistant_message`,
-- `assistant_allowance`, `start_assistant_job` and the photo steps read, so all of them count
-- alike. Each message and each photo read is charged its input and output tokens less nine tenths,
-- rounded down, of the input tokens read from the cache. A row recorded without cache tokens is
-- charged as it was. Changes no table and no row; the budgets stay as they are set.
--
-- Revert, run once against production before `revert_assistant_cache_tokens()`:
-- `select private.revert_assistant_cached_charge();`, then
-- `drop function private.revert_assistant_cached_charge();`. It puts the function back as
-- `20261105210000_assistant_photo_jobs.sql` made it.

create or replace function private.assistant_tokens_today(user_id uuid) returns bigint
language sql
stable
security definer
set search_path = ''
as $$
  select coalesce(sum(used.input_tokens::bigint + used.output_tokens
    - least(used.cache_read_tokens, used.input_tokens)::bigint * 9 / 10), 0)::bigint
  from (
    select m.input_tokens, m.output_tokens, m.cache_read_tokens
    from private.assistant_messages as m
    where m.user_id = assistant_tokens_today.user_id
      and m.created_at >= date_trunc('day', now(), 'Asia/Seoul')
    union all
    select s.input_tokens, s.output_tokens, s.cache_read_tokens
    from private.assistant_job_steps as s
    where s.user_id = assistant_tokens_today.user_id
      and s.created_at >= date_trunc('day', now(), 'Asia/Seoul')
  ) as used;
$$;

-- The revert in the header.
create function private.revert_assistant_cached_charge() returns void
language plpgsql
set search_path = ''
as $revert$
begin
  execute $sql$
    create or replace function private.assistant_tokens_today(user_id uuid) returns bigint
    language sql
    stable
    security definer
    set search_path = ''
    as $$
      select (
        select coalesce(sum(m.input_tokens::bigint + m.output_tokens), 0)
        from private.assistant_messages as m
        where m.user_id = assistant_tokens_today.user_id
          and m.created_at >= date_trunc('day', now(), 'Asia/Seoul')
      ) + (
        select coalesce(sum(s.input_tokens::bigint + s.output_tokens), 0)
        from private.assistant_job_steps as s
        where s.user_id = assistant_tokens_today.user_id
          and s.created_at >= date_trunc('day', now(), 'Asia/Seoul')
      );
    $$
  $sql$;
end;
$revert$;

revoke all on function private.revert_assistant_cached_charge() from public, anon, authenticated;
