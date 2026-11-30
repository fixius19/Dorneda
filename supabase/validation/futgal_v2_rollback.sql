begin;

-- 20261130133000_official_player_stats.sql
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

-- 20261130134000_identity_review.sql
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

-- 20261130135000_apply_identity_candidates.sql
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

-- 20261130140000_reconcile_events.sql
create function public.reconcile_futgal_events() returns jsonb
language plpgsql security invoker set search_path='' as $$
declare result jsonb; removed bigint; run_id uuid;
begin
perform pg_advisory_xact_lock(3990553);
insert into public.sync_runs(status,details) values ('running',jsonb_build_object('phase','event_reconciliation')) returning id into run_id;
result := public.normalize_futgal_events();
-- The normalizer validates the source before stale rows are removed.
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

-- 20261130141000_reconcile_lineups.sql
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
delete from public.match_lineups l
using public.match_reports r, public.matches m, public.players p
where l.match_id=r.match_id and m.id=r.match_id and p.id=l.player_id
and m.competition_id='2026-2027-liga'
and p.source_identity like '2026-2027:'||l.team_id||':%'
and l.minutes is null
and not exists (
 select 1 from (values
 (m.home_team_id,r.payload->'equipo_local'->'titulares'),
 (m.home_team_id,r.payload->'equipo_local'->'suplentes'),
 (m.away_team_id,r.payload->'equipo_visitante'->'titulares'),
 (m.away_team_id,r.payload->'equipo_visitante'->'suplentes')
 ) x(team_id,items)
 cross join lateral jsonb_array_elements(x.items) j(item)
 where x.team_id=l.team_id and upper(trim(j.item->>'jugador'))=upper(trim(p.name))
);
get diagnostics removed=row_count;
return result||jsonb_build_object('removed_stale_lineups',removed);
end $$;
revoke all on function public.reconcile_futgal_lineups() from public,anon,authenticated;
grant execute on function public.reconcile_futgal_lineups() to service_role;

-- 20261130142000_normalize_pipeline.sql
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

select public.normalize_futgal_pipeline() as pipeline_result;
select count(*) as players from public.players;
select count(*) as lineups from public.match_lineups;
select count(*) as events from public.match_events;
select count(*) as reports from public.match_reports;
select count(*) as staff_assignments from public.match_staff;
select review_status,count(*) from public.review_futgal_identities() group by review_status;
select relname,relrowsecurity from pg_class where oid in ('public.futgal_identity_observations'::regclass,'public.futgal_player_stats'::regclass);
rollback;
select to_regclass('public.futgal_player_stats') is null as stats_rolled_back,
to_regprocedure('public.normalize_futgal_pipeline()') is null as pipeline_rolled_back;
