create function public.import_and_normalize_futgal_cup(p_teams jsonb,p_matches jsonb,p_reports jsonb) returns jsonb language plpgsql security invoker set search_path='' as $$
declare r jsonb;
begin
perform pg_advisory_xact_lock(3990553);
if exists(select 1 from public.matches m where m.competition_id='2026-2027-copa1' and not exists(select 1 from jsonb_populate_recordset(null::public.matches,p_matches) n where n.id=m.id and (m.official_report_id is null or n.official_report_id=m.official_report_id))) then raise exception 'Cup snapshot regression'; end if;
r:=public.import_futgal_cup(p_teams,p_matches,p_reports);
perform public.normalize_futgal_cup_lineups();
perform public.normalize_futgal_cup_events();
perform public.normalize_futgal_cup_staff();
return r;
end $$;
revoke all on function public.import_and_normalize_futgal_cup(jsonb,jsonb,jsonb) from public,anon,authenticated;
grant execute on function public.import_and_normalize_futgal_cup(jsonb,jsonb,jsonb) to service_role;