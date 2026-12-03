-- Apply before deploying the matching web and workflow changes.
create table public.sports_sync_status (
 id text primary key check (id = 'futgal'),
 completed_at timestamptz not null
);
alter table public.sports_sync_status enable row level security;
revoke all on public.sports_sync_status from public, anon, authenticated;
grant select on public.sports_sync_status to anon, authenticated;
grant select, insert, update on public.sports_sync_status to service_role;
create policy sports_sync_public_read on public.sports_sync_status for select to anon, authenticated using (true);
