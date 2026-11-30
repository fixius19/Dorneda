begin;
select pg_advisory_xact_lock(3990553);
create or replace function public.normalize_futgal_lineups() returns jsonb language plpgsql security invoker set search_path='' as $$
declare n integer;
begin
perform pg_advisory_xact_lock(3990553);
create temporary table dorneda_lineup_stage on commit drop as
select r.match_id, x.team_id, p.value->>'jugador' as name, p.value->>'dorsal' as dorsal, x.starter, nullif(p.value->>'futgal_id','') as official_id,
'2026-2027:'||x.team_id||':'||upper(trim(p.value->>'jugador')) as identity
from public.match_reports r join public.matches m on m.id=r.match_id
cross join lateral (values
(m.home_team_id,true,r.payload->'equipo_local'->'titulares'),
(m.home_team_id,false,r.payload->'equipo_local'->'suplentes'),
(m.away_team_id,true,r.payload->'equipo_visitante'->'titulares'),
(m.away_team_id,false,r.payload->'equipo_visitante'->'suplentes')
) x(team_id,starter,items)
cross join lateral jsonb_array_elements(coalesce(x.items,'[]'::jsonb)) p
where m.competition_id='2026-2027-liga';
if not exists(select 1 from pg_temp.dorneda_lineup_stage) or exists(select 1 from pg_temp.dorneda_lineup_stage where nullif(trim(name),'') is null) or exists(select 1 from pg_temp.dorneda_lineup_stage group by match_id,identity having count(*)>1) then raise exception 'Invalid lineups'; end if;
update pg_temp.dorneda_lineup_stage s set identity=p.source_identity from public.players p where p.futgal_id=s.official_id and p.source_identity is not null;
if exists(select 1 from pg_temp.dorneda_lineup_stage group by match_id,identity having count(*)>1) then raise exception 'Conflicting official identities'; end if;
if exists(select 1 from pg_temp.dorneda_lineup_stage s join public.players p on p.source_identity=s.identity where p.futgal_id is not null and s.official_id is not null and p.futgal_id<>s.official_id) then raise exception 'Official identity mismatch'; end if;
insert into public.players(name,source_identity) select min(name),identity from pg_temp.dorneda_lineup_stage group by identity on conflict(source_identity) do nothing;
insert into public.squads(season_id,team_id,player_id) select distinct '2026-2027',s.team_id,p.id from pg_temp.dorneda_lineup_stage s join public.players p on p.source_identity=s.identity on conflict do nothing;
insert into public.match_lineups(match_id,player_id,team_id,starter,dorsal) select s.match_id,p.id,s.team_id,s.starter,s.dorsal from pg_temp.dorneda_lineup_stage s join public.players p on p.source_identity=s.identity on conflict(match_id,player_id) do update set starter=excluded.starter,dorsal=excluded.dorsal;
get diagnostics n=row_count;
return jsonb_build_object('lineups',n,'identities',(select count(distinct identity) from pg_temp.dorneda_lineup_stage));
end $$;
revoke all on function public.normalize_futgal_lineups() from public,anon,authenticated;
grant execute on function public.normalize_futgal_lineups() to service_role;

alter table public.match_events add column if not exists source_payload jsonb;
alter table public.match_events add column if not exists minute_raw text;
create or replace function public.normalize_futgal_events() returns jsonb language plpgsql security invoker set search_path='' as $$
declare n integer;
begin
perform pg_advisory_xact_lock(3990553);
create temporary table dorneda_event_stage on commit drop as
select r.match_id,x.team_id,x.kind||':'||e.ord::text as source_key,e.item,
case when x.kind='goal' then case e.item->>'tipo_gol' when 'Gol normal' then 'goal' when 'Gol de penalti' then 'penalty_goal' when 'Gol en propia puerta' then 'own_goal' end
else case e.item->>'tipo' when 'amarilla' then 'yellow_card' when 'roja' then 'red_card' end end as event_type
from public.match_reports r join public.matches m on m.id=r.match_id
cross join lateral (values
(null::text,'goal',r.payload->'goles'),
(m.home_team_id,'home_card',r.payload->'equipo_local'->'tarjetas'),
(m.away_team_id,'away_card',r.payload->'equipo_visitante'->'tarjetas')
) x(team_id,kind,items)
cross join lateral jsonb_array_elements(coalesce(x.items,'[]'::jsonb)) with ordinality e(item,ord)
where m.competition_id='2026-2027-liga';
if not exists(select 1 from pg_temp.dorneda_event_stage) or exists(select 1 from pg_temp.dorneda_event_stage where event_type is null) then raise exception 'Unknown or empty events'; end if;
create temporary table dorneda_event_resolved on commit drop as
select s.*, q.player_id,coalesce(s.team_id,q.team_id) as resolved_team,q.matches
from pg_temp.dorneda_event_stage s
cross join lateral (select count(*) as matches,(array_agg(l.player_id))[1] as player_id,min(l.team_id) as team_id
from public.match_lineups l join public.players p on p.id=l.player_id
where l.match_id=s.match_id and (s.team_id is null or l.team_id=s.team_id)
and (upper(trim(p.name))=upper(trim(s.item->>'jugador')) or exists (select 1 from public.match_reports r cross join lateral jsonb_array_elements(case when l.team_id=(select home_team_id from public.matches where id=l.match_id) then (r.payload->'equipo_local'->'titulares')||(r.payload->'equipo_local'->'suplentes') else (r.payload->'equipo_visitante'->'titulares')||(r.payload->'equipo_visitante'->'suplentes') end) j where r.match_id=l.match_id and j->>'futgal_id'=p.futgal_id and upper(trim(j->>'jugador'))=upper(trim(s.item->>'jugador'))))) q;
if exists(select 1 from pg_temp.dorneda_event_resolved where team_id is null and matches<>1) then raise exception 'Unresolved goals'; end if;
insert into public.match_events(match_id,player_id,team_id,event_type,minute,source_key,source_payload,minute_raw)
select match_id,case when matches=1 then player_id end,resolved_team,event_type,
case when item->>'minuto' ~ '^[0-9]{1,3}' then substring(item->>'minuto' from '^[0-9]{1,3}')::integer end,
'futgal:'||source_key,item,item->>'minuto'
from pg_temp.dorneda_event_resolved
on conflict(match_id,source_key) do update set player_id=excluded.player_id,team_id=excluded.team_id,event_type=excluded.event_type,minute=excluded.minute,source_payload=excluded.source_payload,minute_raw=excluded.minute_raw;
get diagnostics n=row_count;
return jsonb_build_object('events',n,'unresolved_cards',(select count(*) from pg_temp.dorneda_event_resolved where team_id is not null and matches<>1));
end $$;
revoke all on function public.normalize_futgal_events() from public,anon,authenticated;
grant execute on function public.normalize_futgal_events() to service_role;
create or replace function public.collect_futgal_identity_observations() returns bigint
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
join public.players p on p.id=l.player_id and (p.futgal_id=j.item->>'futgal_id' or (p.futgal_id is null and upper(trim(p.name))=upper(trim(j.item->>'jugador'))))
where j.item->>'futgal_id' ~ '^[0-9]+$'
on conflict do nothing;
get diagnostics n=row_count;
return n;
end $$;
create or replace function public.link_futgal_identity_candidates() returns bigint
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

do $$
declare r record;
begin
for r in select * from (values
('54333534-445b-464e-b3f6-24b0f2718cd3'::uuid,'fd4f7a33-5b39-4852-a7a5-770d2e6aae1a'::uuid,'28863703',1),
('4ad2c0af-8696-49af-be26-7944d8e4864a'::uuid,'a8fc354d-c7e5-4f8c-b923-43a3782cda9e'::uuid,'25151',5)
) v(old_id,keep_id,official_id,n) loop
if not exists(select 1 from public.players where id=r.old_id and futgal_id is null) or not exists(select 1 from public.players where id=r.keep_id and futgal_id=r.official_id) then raise exception 'Unexpected identities'; end if;
if exists(select 1 from public.player_notes where player_id=r.old_id) or exists(select 1 from public.player_fees where player_id=r.old_id) or exists(select 1 from public.match_events where player_id=r.old_id) or exists(select 1 from public.futgal_identity_observations where player_id=r.old_id) then raise exception 'Associated data'; end if;
if (select count(*) from public.match_lineups where player_id=r.old_id)<>r.n or exists(select 1 from public.match_lineups a where a.player_id=r.old_id and not exists(select 1 from public.match_lineups b where b.player_id=r.keep_id and b.match_id=a.match_id and b.team_id=a.team_id and b.dorsal=a.dorsal and b.starter=a.starter and (a.minutes is null or a.minutes=b.minutes))) then raise exception 'Lineup mismatch'; end if;
if exists(select 1 from public.squads a where a.player_id=r.old_id and not exists(select 1 from public.squads b where b.player_id=r.keep_id and b.season_id=a.season_id and b.team_id=a.team_id)) then raise exception 'Squad mismatch'; end if;
delete from public.match_lineups where player_id=r.old_id;
delete from public.squads where player_id=r.old_id;
delete from public.players where id=r.old_id;
end loop;
perform public.normalize_futgal_pipeline();
if (select count(*) from public.players)<>408 or (select count(*) from public.match_lineups)<>2956 or (select count(*) from public.match_events)<>646 or (select count(*) from public.match_reports)<>88 or (select count(*) from public.players where futgal_id is not null)<>397 or (select count(*) from public.squads)<>408 then raise exception 'Unexpected final counts'; end if;
end $$;
select (select count(*) from public.players) jugadores,(select count(*) from public.players where futgal_id is not null) identificados,(select count(*) from public.match_lineups) convocatorias,(select count(*) from public.match_events) eventos,(select count(*) from public.match_reports) actas,(select count(*) from public.squads) plantillas;
rollback;
