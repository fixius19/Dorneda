-- Review only: apply after approval and rollback validation.
create table public.provisional_match_results (
  match_id text primary key references public.matches(id) on delete cascade,
  home_score integer not null check (home_score between 0 and 99),
  away_score integer not null check (away_score between 0 and 99),
  observed_at timestamptz not null,
  source text not null default 'FUTGAL_CALENDAR' check (source = 'FUTGAL_CALENDAR')
);
alter table public.provisional_match_results enable row level security;
revoke all on public.provisional_match_results from public, anon, authenticated, service_role;
grant select on public.provisional_match_results to anon, authenticated;
grant select, insert, update, delete on public.provisional_match_results to service_role;
create policy provisional_unconfirmed_read on public.provisional_match_results
for select to anon, authenticated using (
  exists (select 1 from public.matches m where m.id = match_id
    and m.home_score is null and m.away_score is null and m.official_report_id is null)
);
-- Official results always take precedence; no changes to matches or player statistics.
