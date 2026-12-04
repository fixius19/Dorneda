begin;
create table public.futgal_run_metrics (
 competition text not null check (competition in ('league','cup')),
 run_id bigint not null check(run_id>0),
 run_attempt integer not null check(run_attempt>0),
 recorded_at timestamptz not null default now(),
 reused integer not null check(reused between 0 and 10000),
 requested integer not null check(requested between 0 and 10000),
 retried integer check(retried between 0 and 10000),
 elapsed_seconds integer not null check(elapsed_seconds between 0 and 86400),
 primary key(competition,run_id,run_attempt),
 check(retried is null or retried<=requested)
);
create index futgal_run_metrics_recent on public.futgal_run_metrics(competition,recorded_at desc);
alter table public.futgal_run_metrics enable row level security;
revoke all on public.futgal_run_metrics from public,anon,authenticated,service_role;
grant select on public.futgal_run_metrics to authenticated;
grant select,insert,update on public.futgal_run_metrics to service_role;
create policy admin_read_metrics on public.futgal_run_metrics for select to authenticated using ((select public.is_dorneda_admin()));
commit;
