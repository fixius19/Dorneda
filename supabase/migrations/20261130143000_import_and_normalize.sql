begin;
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
commit;
