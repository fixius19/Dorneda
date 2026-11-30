begin;
create function public.import_futgal_league(p_teams jsonb,p_matches jsonb) returns jsonb language plpgsql security invoker set search_path = '' as $$
begin
  perform pg_advisory_xact_lock(3990553);
  if jsonb_array_length(p_teams) <> 16 or jsonb_array_length(p_matches) <> 240 then raise exception 'Unexpected league size'; end if;
  if exists(select 1 from public.matches m where m.competition_id='2026-2027-liga' and not exists(select 1 from jsonb_populate_recordset(null::public.matches,p_matches) n where n.id=m.id and (m.official_report_id is null or (n.official_report_id=m.official_report_id and n.home_score is not null and n.away_score is not null)))) then raise exception 'Existing match or report would regress'; end if;
  insert into public.teams select * from jsonb_populate_recordset(null::public.teams,p_teams) on conflict(id) do update set name=excluded.name;
  insert into public.matches select * from jsonb_populate_recordset(null::public.matches,p_matches) on conflict(id) do update set round_number=excluded.round_number, kickoff=excluded.kickoff, home_score=excluded.home_score, away_score=excluded.away_score, official_report_id=excluded.official_report_id,status=excluded.status,venue=excluded.venue,referee=excluded.referee,report_url=excluded.report_url,source_date=excluded.source_date,source_time=excluded.source_time;
  return jsonb_build_object('teams',16,'matches',240);
end $$;
revoke all on function public.import_futgal_league(jsonb,jsonb) from public,anon,authenticated;
grant execute on function public.import_futgal_league(jsonb,jsonb) to service_role;
commit;
