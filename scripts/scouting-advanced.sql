create table public.scouting_artifacts(id uuid primary key default gen_random_uuid(),team_id text not null references public.teams(id),season_id text not null references public.seasons(id),kind text not null check(kind in ('board','report')),title text not null check(length(title) between 1 and 150),payload jsonb not null check(jsonb_typeof(payload)='object' and octet_length(payload::text)<=500000),created_at timestamptz not null default now());
alter table public.scouting_artifacts enable row level security;
revoke all on public.scouting_artifacts from public,anon,authenticated;
grant select,insert on public.scouting_artifacts to authenticated;
create policy scouting_artifacts_read on public.scouting_artifacts for select to authenticated using ((select public.is_dorneda_staff()));
create policy scouting_artifacts_insert on public.scouting_artifacts for insert to authenticated with check ((select public.is_dorneda_staff()));
create index scouting_artifacts_lookup on public.scouting_artifacts(team_id,season_id,created_at desc);