-- The last step of a restore, run on its own once the services answer and the checks of
-- post-restore.sql and fill-vault.sql have passed: docs/architecture/server.md, "Restore into another Postgres".
\set ON_ERROR_STOP on
select cron.alter_job(j.jobid, active := true) from cron.job as j;
select jobname, schedule, active from cron.job order by jobname;
