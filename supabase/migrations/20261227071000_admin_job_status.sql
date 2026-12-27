-- The admin area's scheduled jobs (ADR 0296): new `admin_job_status`.
--
-- Changes no row and no existing object.
--
-- Revert: drop `admin_job_status()`.

-- Each scheduled job by name: its schedule, and when its latest finished run started and whether
-- it succeeded, both null before one. The error text of a failure is not answered.
create function public.admin_job_status()
returns table (job text, schedule text, last_run_at timestamptz, succeeded boolean)
language plpgsql
stable
security definer
set search_path = ''
as $$
begin
  perform private.require_admin();
  return query
  select j.jobname::text, j.schedule::text, r.start_time, r.status = 'succeeded'
  from cron.job as j
  left join lateral (
    select d.start_time, d.status
    from cron.job_run_details as d
    where d.jobid = j.jobid and d.status in ('succeeded', 'failed')
    order by d.runid desc
    limit 1
  ) as r on true
  order by j.jobname;
end;
$$;

revoke all on function public.admin_job_status() from public, anon;
grant execute on function public.admin_job_status() to authenticated;
