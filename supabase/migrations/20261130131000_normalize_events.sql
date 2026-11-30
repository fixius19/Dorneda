begin;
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
and upper(trim(p.name))=upper(trim(s.item->>'jugador'))) q;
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
commit;
