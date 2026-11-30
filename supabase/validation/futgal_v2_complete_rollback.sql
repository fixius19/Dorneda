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

create function public.review_futgal_identities()
returns table(player_id uuid, observed_ids text[], review_status text)
language sql stable security invoker set search_path='' as $$
with observations as (
 select o.player_id, array_agg(distinct o.futgal_id order by o.futgal_id) ids
 from public.futgal_identity_observations o
 join public.match_lineups l on l.match_id=o.match_id and l.player_id=o.player_id
 group by o.player_id
), collisions as (
 select o.futgal_id from public.futgal_identity_observations o
 group by o.futgal_id having count(distinct o.player_id)>1
)
select p.id, coalesce(o.ids,array[]::text[]),
case when o.ids is null then 'missing'
when cardinality(o.ids)>1 then 'conflicting_ids'
when p.futgal_id is not null and p.futgal_id<>o.ids[1] then 'existing_id_conflict'
when exists(select 1 from public.players other where other.id<>p.id and other.futgal_id=o.ids[1]) then 'existing_owner_conflict'
when exists(select 1 from collisions c where c.futgal_id=o.ids[1]) then 'shared_id_review'
else 'candidate' end
from public.players p left join observations o on o.player_id=p.id
$$;
revoke all on function public.review_futgal_identities() from public,anon,authenticated;
grant execute on function public.review_futgal_identities() to service_role;

create function public.collect_futgal_identity_observations() returns bigint
language plpgsql security invoker set search_path='' as $$
declare n bigint;
begin
perform pg_advisory_xact_lock(3990553);
insert into public.futgal_identity_observations(match_id,player_id,futgal_id)
select distinct r.match_id,l.player_id,j.item->>'futgal_id'
from public.match_reports r join public.matches m on m.id=r.match_id
cross join lateral (values
(m.home_team_id,true,r.payload->'equipo_local'->'titulares'),
(m.home_team_id,false,r.payload->'equipo_local'->'suplentes'),
(m.away_team_id,true,r.payload->'equipo_visitante'->'titulares'),
(m.away_team_id,false,r.payload->'equipo_visitante'->'suplentes')) x(team_id,starter,items)
cross join lateral jsonb_array_elements(coalesce(x.items,'[]'::jsonb)) j(item)
join public.match_lineups l on l.match_id=r.match_id and l.team_id=x.team_id and l.starter=x.starter and l.dorsal=j.item->>'dorsal'
join public.players p on p.id=l.player_id and upper(trim(p.name))=upper(trim(j.item->>'jugador'))
where j.item->>'futgal_id' ~ '^[0-9]+$'
on conflict do nothing;
get diagnostics n=row_count;
return n;
end $$;
create function public.link_futgal_identity_candidates() returns bigint
language plpgsql security invoker set search_path='' as $$
declare n bigint;
begin
perform pg_advisory_xact_lock(3990553);
update public.players p set futgal_id=r.observed_ids[1]
from public.review_futgal_identities() r
where p.id=r.player_id and p.futgal_id is null and r.review_status='candidate'
and (select count(distinct o.match_id) from public.futgal_identity_observations o where o.player_id=p.id and o.futgal_id=r.observed_ids[1])>=2;
get diagnostics n=row_count;
return n;
end $$;
revoke all on function public.collect_futgal_identity_observations(),public.link_futgal_identity_candidates() from public,anon,authenticated;
grant execute on function public.collect_futgal_identity_observations(),public.link_futgal_identity_candidates() to service_role;

create function public.reconcile_futgal_events() returns jsonb
language plpgsql security invoker set search_path='' as $$
declare result jsonb; removed bigint; run_id uuid;
begin
perform pg_advisory_xact_lock(3990553);
insert into public.sync_runs(status,details) values ('running',jsonb_build_object('phase','event_reconciliation')) returning id into run_id;
if exists (
 select 1 from public.match_reports r join public.matches m on m.id=r.match_id
 where m.competition_id='2026-2027-liga' and (
 jsonb_typeof(r.payload->'goles') is distinct from 'array' or
 jsonb_typeof(r.payload->'equipo_local'->'tarjetas') is distinct from 'array' or
 jsonb_typeof(r.payload->'equipo_visitante'->'tarjetas') is distinct from 'array')
) then raise exception 'Incomplete official events'; end if;
result := public.normalize_futgal_events();
-- Only source-owned event keys are eligible for reconciliation.
delete from public.match_events e
using public.match_reports r, public.matches m
where e.match_id=r.match_id and m.id=r.match_id
and m.competition_id='2026-2027-liga'
and e.source_key like 'futgal:%'
and not exists (
 select 1 from (values
 ('goal',r.payload->'goles'),
 ('home_card',r.payload->'equipo_local'->'tarjetas'),
 ('away_card',r.payload->'equipo_visitante'->'tarjetas')
 ) x(kind,items)
 cross join lateral jsonb_array_elements(coalesce(x.items,'[]'::jsonb)) with ordinality j(item,ord)
 where e.source_key='futgal:'||x.kind||':'||j.ord::text
);
get diagnostics removed=row_count;
update public.match_events e set staff_id=null
from public.matches m where m.id=e.match_id and m.competition_id='2026-2027-liga'
and e.source_key like 'futgal:%' and e.staff_id is not null;
perform public.normalize_futgal_staff();
result := result || jsonb_build_object('removed_stale_events',removed);
update public.sync_runs set status='success',finished_at=now(),details=result where id=run_id;
return result;
end $$;
revoke all on function public.reconcile_futgal_events() from public,anon,authenticated;
grant execute on function public.reconcile_futgal_events() to service_role;

create function public.reconcile_futgal_lineups() returns jsonb
language plpgsql security invoker set search_path='' as $$
declare result jsonb; removed bigint;
begin
perform pg_advisory_xact_lock(3990553);
if exists (
 select 1 from public.match_reports r join public.matches m on m.id=r.match_id
 cross join lateral (values (r.payload->'equipo_local'),(r.payload->'equipo_visitante')) x(team)
 where m.competition_id='2026-2027-liga'
 and (jsonb_typeof(x.team->'titulares') is distinct from 'array'
 or jsonb_typeof(x.team->'suplentes') is distinct from 'array'
 or jsonb_array_length(case when jsonb_typeof(x.team->'titulares')='array' then x.team->'titulares' else '[]'::jsonb end) not between 7 and 11)
) then raise exception 'Incomplete official lineup'; end if;
result := public.normalize_futgal_lineups();
-- Preserve existing lineups until row-level provenance is established.
removed := 0;
return result||jsonb_build_object('removed_stale_lineups',removed);
end $$;
revoke all on function public.reconcile_futgal_lineups() from public,anon,authenticated;
grant execute on function public.reconcile_futgal_lineups() to service_role;

create function public.normalize_futgal_pipeline() returns jsonb
language plpgsql security invoker set search_path='' as $$
declare lineups jsonb; events jsonb; observations bigint; linked bigint;
begin
perform pg_advisory_xact_lock(3990553);
lineups := public.reconcile_futgal_lineups();
observations := public.collect_futgal_identity_observations();
linked := public.link_futgal_identity_candidates();
events := public.reconcile_futgal_events();
return jsonb_build_object('lineups',lineups,'events',events,'new_observations',observations,'linked_players',linked);
end $$;
revoke all on function public.normalize_futgal_pipeline() from public,anon,authenticated;
grant execute on function public.normalize_futgal_pipeline() to service_role;

create function public.import_futgal_snapshot(p_teams jsonb,p_matches jsonb,p_reports jsonb,p_standings jsonb)
returns jsonb language plpgsql security invoker set search_path='' as $$
declare normalized jsonb;
begin
perform pg_advisory_xact_lock(3990553);
perform public.import_futgal_league(p_teams,p_matches);
perform public.import_futgal_reports(p_reports);
perform public.import_futgal_standings(p_standings);
normalized := public.normalize_futgal_pipeline();
return normalized;
end $$;
revoke all on function public.import_futgal_snapshot(jsonb,jsonb,jsonb,jsonb) from public,anon,authenticated;
grant execute on function public.import_futgal_snapshot(jsonb,jsonb,jsonb,jsonb) to service_role;

create function public.import_futgal_player_stats(p_rows jsonb) returns bigint
language plpgsql security invoker set search_path='' as $$
declare n bigint;
begin
perform pg_advisory_xact_lock(3990553);
if jsonb_typeof(p_rows) is distinct from 'array' then raise exception 'Expected array'; end if;
if jsonb_array_length(p_rows)>50 then raise exception 'Batch too large'; end if;
if exists (
 select 1 from jsonb_populate_recordset(null::public.futgal_player_stats,p_rows) s
 where s.fetched_at is null or s.fetched_at>now()+interval '5 minutes'
 or not exists(select 1 from public.players p join public.squads q on q.player_id=p.id
 join public.competitions c on c.season_id=q.season_id
 where p.futgal_id=s.futgal_id and q.team_id=s.team_id and c.id=s.competition_id)
) then raise exception 'Unverified statistics identity or timestamp'; end if;
insert into public.futgal_player_stats as old
select * from jsonb_populate_recordset(null::public.futgal_player_stats,p_rows)
on conflict(futgal_id,competition_id,team_id) do update set
called_up=excluded.called_up,starts=excluded.starts,bench=excluded.bench,played=excluded.played,
goals=excluded.goals,yellow_cards=excluded.yellow_cards,double_yellow_cards=excluded.double_yellow_cards,
red_cards=excluded.red_cards,fetched_at=excluded.fetched_at
where excluded.fetched_at>old.fetched_at;
get diagnostics n=row_count;
return n;
end $$;
revoke all on function public.import_futgal_player_stats(jsonb) from public,anon,authenticated;
grant execute on function public.import_futgal_player_stats(jsonb) to service_role;

create function public.futgal_stats_targets()
returns table(futgal_id text,report_id text,competition_id text,team_id text,"expectedHeading" text,"expectedTeam" text,"expectedCompetition" text,"expectedSeason" text)
language sql stable security invoker set search_path='' as $$
select p.futgal_id,r.official_report_id,m.competition_id,l.team_id,p.name,t.name,c.name,s.name
from public.players p
join lateral (
 select ml.* from public.match_lineups ml
 join public.matches mm on mm.id=ml.match_id
 join public.futgal_identity_observations o on o.match_id=ml.match_id and o.player_id=ml.player_id and o.futgal_id=p.futgal_id
 where ml.player_id=p.id and ml.team_id='3990553' and mm.competition_id='2026-2027-liga'
 order by mm.round_number desc,ml.match_id limit 1
) l on true
join public.matches m on m.id=l.match_id
join public.match_reports r on r.match_id=m.id
join public.teams t on t.id=l.team_id
join public.competitions c on c.id=m.competition_id
join public.seasons s on s.id=c.season_id
left join public.futgal_player_stats st on st.futgal_id=p.futgal_id and st.team_id=l.team_id and st.competition_id=m.competition_id
where p.futgal_id is not null
and exists(select 1 from public.review_futgal_identities() v where v.player_id=p.id and v.review_status='candidate')
and (st.fetched_at is null or st.fetched_at<now()-interval '24 hours')
order by st.fetched_at nulls first,p.futgal_id limit 20
$$;
revoke all on function public.futgal_stats_targets() from public,anon,authenticated;
grant execute on function public.futgal_stats_targets() to service_role;
create temp table baseline_counts as select (select count(*) from public.match_lineups) as lineups,(select count(*) from public.match_events) as events;
select public.normalize_futgal_pipeline();
select public.import_futgal_player_stats('[]'::jsonb) as empty_batch;
select count(*) as eligible_targets from public.futgal_stats_targets();
do $$ begin
if (select count(*) from public.match_lineups)<(select lineups from baseline_counts) then raise exception 'Lineup loss'; end if;
if has_function_privilege('authenticated','public.import_futgal_snapshot(jsonb,jsonb,jsonb,jsonb)','execute') or has_function_privilege('anon','public.futgal_stats_targets()','execute') then raise exception 'Unexpected public permissions'; end if;
end $$;
rollback;
select to_regprocedure('public.import_futgal_snapshot(jsonb,jsonb,jsonb,jsonb)') is null as snapshot_rolled_back,to_regprocedure('public.futgal_stats_targets()') is null as targets_rolled_back,(select count(*) from public.match_lineups) as lineups,(select count(*) from public.match_events) as events;
