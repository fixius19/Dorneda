begin;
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
commit;
