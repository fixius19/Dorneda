begin;
create table public.match_reports (
 match_id text primary key references public.matches(id),
 official_report_id text not null unique,
 payload jsonb not null check(jsonb_typeof(payload)='object'),
 source_extracted_at timestamptz not null
);
alter table public.match_reports enable row level security;
revoke all on public.match_reports from anon, authenticated;
grant select on public.match_reports to authenticated;
grant all on public.match_reports to service_role;
create policy admin_read on public.match_reports for select to authenticated using(public.is_dorneda_admin());
commit;
