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
-- Preserve existing lineups until row-level provenance is established.
removed := 0;
return result||jsonb_build_object('removed_stale_lineups',removed);
end $$;
revoke all on function public.reconcile_futgal_lineups() from public,anon,authenticated;
grant execute on function public.reconcile_futgal_lineups() to service_role;
commit;
