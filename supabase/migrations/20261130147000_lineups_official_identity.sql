begin;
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
commit;
