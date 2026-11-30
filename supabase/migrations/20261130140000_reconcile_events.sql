begin;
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
commit;
