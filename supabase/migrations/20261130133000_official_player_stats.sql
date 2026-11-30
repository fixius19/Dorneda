begin;
create table public.futgal_identity_observations (
 match_id text not null references public.matches,
 player_id uuid not null references public.players,
 futgal_id text not null check(futgal_id ~ '^[0-9]+$'),
 observed_at timestamptz not null default now(),
 primary key(match_id,player_id,futgal_id)
);
create table public.futgal_player_stats (
 futgal_id text not null check(futgal_id ~ '^[0-9]+$'),
 competition_id text not null references public.competitions,
 team_id text not null references public.teams,
 called_up integer not null check(called_up >= 0),
 starts integer not null check(starts >= 0),
 bench integer not null check(bench >= 0),
 played integer not null check(played between 0 and called_up),
 goals integer not null check(goals >= 0),
 yellow_cards integer not null check(yellow_cards >= 0),
 double_yellow_cards integer not null check(double_yellow_cards >= 0),
 red_cards integer not null check(red_cards >= 0),
 fetched_at timestamptz not null,
 primary key(futgal_id,competition_id,team_id),
 check(starts+bench=called_up)
);
alter table public.futgal_identity_observations enable row level security;
alter table public.futgal_player_stats enable row level security;
revoke all on public.futgal_identity_observations,public.futgal_player_stats from anon,authenticated;
grant select on public.futgal_identity_observations,public.futgal_player_stats to authenticated;
grant all on public.futgal_identity_observations,public.futgal_player_stats to service_role;
create policy admin_read on public.futgal_identity_observations for select to authenticated using(public.is_dorneda_admin());
create policy admin_read on public.futgal_player_stats for select to authenticated using(public.is_dorneda_admin());
commit;
