CREATE OR REPLACE FUNCTION public.normalize_futgal_cup_events()
 RETURNS jsonb
 LANGUAGE plpgsql
 SET search_path TO ''
AS $function$
declare n integer;
begin
perform pg_advisory_xact_lock(3990553);
create temporary table cup_event_stage on commit drop as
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
where m.competition_id='2026-2027-copa1';
if not exists(select 1 from pg_temp.cup_event_stage) or exists(select 1 from pg_temp.cup_event_stage where event_type is null) then raise exception 'Unknown or empty events'; end if;
create temporary table cup_event_resolved on commit drop as
select s.*, q.player_id,coalesce(s.team_id,q.team_id) as resolved_team,q.matches
from pg_temp.cup_event_stage s
cross join lateral (select count(*) as matches,(array_agg(l.player_id))[1] as player_id,min(l.team_id) as team_id
from public.match_lineups l join public.players p on p.id=l.player_id
where l.match_id=s.match_id and (s.team_id is null or l.team_id=s.team_id)
and (upper(trim(p.name))=upper(trim(s.item->>'jugador')) or exists (select 1 from public.match_reports r cross join lateral jsonb_array_elements(case when l.team_id=(select home_team_id from public.matches where id=l.match_id) then (r.payload->'equipo_local'->'titulares')||(r.payload->'equipo_local'->'suplentes') else (r.payload->'equipo_visitante'->'titulares')||(r.payload->'equipo_visitante'->'suplentes') end) j where r.match_id=l.match_id and j->>'futgal_id'=p.futgal_id and upper(trim(j->>'jugador'))=upper(trim(s.item->>'jugador'))))) q;
if exists(select 1 from pg_temp.cup_event_resolved where team_id is null and matches<>1) then raise exception 'Unresolved goals'; end if;
insert into public.match_events(match_id,player_id,team_id,event_type,minute,source_key,source_payload,minute_raw)
select match_id,case when matches=1 then player_id end,resolved_team,event_type,
case when item->>'minuto' ~ '^[0-9]{1,3}' then substring(item->>'minuto' from '^[0-9]{1,3}')::integer end,
'futgal:'||source_key,item,item->>'minuto'
from pg_temp.cup_event_resolved
on conflict(match_id,source_key) do update set player_id=excluded.player_id,team_id=excluded.team_id,event_type=excluded.event_type,minute=excluded.minute,source_payload=excluded.source_payload,minute_raw=excluded.minute_raw;
get diagnostics n=row_count;
return jsonb_build_object('events',n,'unresolved_cards',(select count(*) from pg_temp.cup_event_resolved where team_id is not null and matches<>1));
end $function$
;
CREATE OR REPLACE FUNCTION public.normalize_futgal_cup_staff()
 RETURNS jsonb
 LANGUAGE plpgsql
 SET search_path TO ''
AS $function$
begin
perform pg_advisory_xact_lock(3990553);
create temporary table cup_staff_stage on commit drop as
select r.match_id,x.team_id,c.key as role,trim(c.value) as name,upper(trim(c.value)) as normalized_name
from public.match_reports r join public.matches m on m.id=r.match_id
cross join lateral (values (m.home_team_id,r.payload->'equipo_local'->'cuerpo_tecnico'),(m.away_team_id,r.payload->'equipo_visitante'->'cuerpo_tecnico')) x(team_id,staff)
cross join lateral jsonb_each_text(x.staff) c
where m.competition_id='2026-2027-copa1' and upper(trim(c.value)) not in ('NO PRESENTA','');
insert into public.technical_staff(season_id,team_id,name,normalized_name)
select '2026-2027',team_id,min(name),normalized_name from pg_temp.cup_staff_stage group by team_id,normalized_name on conflict(season_id,team_id,normalized_name) do nothing;
insert into public.match_staff(match_id,staff_id,role)
select distinct s.match_id,t.id,s.role from pg_temp.cup_staff_stage s join public.technical_staff t on t.season_id='2026-2027' and t.team_id=s.team_id and t.normalized_name=s.normalized_name on conflict do nothing;
update public.match_events e set staff_id=t.id
from public.technical_staff t
where exists(select 1 from public.matches m where m.id=e.match_id and m.competition_id='2026-2027-copa1') and e.player_id is null and e.event_type in ('yellow_card','red_card') and t.season_id='2026-2027' and t.team_id=e.team_id and t.normalized_name=upper(trim(e.source_payload->>'jugador'))
and exists(select 1 from public.match_staff ms where ms.match_id=e.match_id and ms.staff_id=t.id);
return jsonb_build_object('assignments',(select count(*) from pg_temp.cup_staff_stage),'identities',(select count(distinct (team_id,normalized_name)) from pg_temp.cup_staff_stage));
end $function$
;
revoke all on function public.normalize_futgal_cup_events(),public.normalize_futgal_cup_staff() from public,anon,authenticated;
grant execute on function public.normalize_futgal_cup_events(),public.normalize_futgal_cup_staff() to service_role;