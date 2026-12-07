CREATE OR REPLACE FUNCTION public.import_futgal_cup(p_teams jsonb, p_matches jsonb, p_reports jsonb)
 RETURNS jsonb
 LANGUAGE plpgsql
 SET search_path TO ''
AS $function$
begin
perform pg_advisory_xact_lock(3990553);
if jsonb_typeof(p_teams) is distinct from 'array' or jsonb_typeof(p_matches) is distinct from 'array' or jsonb_typeof(p_reports) is distinct from 'array' then raise exception 'Invalid payload'; end if;
if jsonb_array_length(p_matches)=0 or jsonb_array_length(p_teams)=0 then raise exception 'Empty snapshot'; end if;
if exists(select 1 from jsonb_to_recordset(p_teams) x(id text,name text,"officialId" text) left join public.teams t on t.id=x.id where x.id is null or x.name is null or x."officialId" is null or x."officialId" !~ '^[0-9]+$' or (t.id is null and x.id<>'futgal-'||x."officialId") or (t.id is not null and t.futgal_id is distinct from x."officialId")) then raise exception 'Invalid team identity'; end if;
if exists(select 1 from jsonb_populate_recordset(null::public.matches,p_matches) x left join public.matches m on m.id=x.id where x.competition_id is distinct from '2026-2027-copa1' or x.id is null or x.id !~ '^2026-2027-copa1-[a-f0-9]{24}$' or x.round_number is null or x.round_number not between 1 and 6 or (m.id is not null and (m.competition_id<>x.competition_id or m.home_team_id<>x.home_team_id or m.away_team_id<>x.away_team_id)) or (m.official_report_id is not null and m.official_report_id is distinct from x.official_report_id)) then raise exception 'Invalid cup match'; end if;
if exists(select 1 from jsonb_populate_recordset(null::public.match_reports,p_reports) r left join jsonb_populate_recordset(null::public.matches,p_matches) m on m.id=r.match_id where m.id is null or r.official_report_id is distinct from m.official_report_id or r.official_report_id is null or r.payload->>'temporada' is distinct from '2026-2027' or (r.payload->'resultado'->>'local')::integer is distinct from m.home_score or (r.payload->'resultado'->>'visitante')::integer is distinct from m.away_score or m.home_score is null) then raise exception 'Invalid cup report'; end if;
if exists(select 1 from jsonb_populate_recordset(null::public.matches,p_matches) m left join jsonb_populate_recordset(null::public.match_reports,p_reports) r on r.match_id=m.id where (m.official_report_id is not null and r.match_id is null) or (m.official_report_id is null and m.home_score is not null)) then raise exception 'Missing report'; end if;
insert into public.teams(id,name,futgal_id,crest_url) select id,name,"officialId",crest from jsonb_to_recordset(p_teams) x(id text,name text,"officialId" text,crest text) on conflict(id) do update set crest_url=coalesce(excluded.crest_url,teams.crest_url)
WHERE (teams.crest_url) IS DISTINCT FROM (coalesce(excluded.crest_url,teams.crest_url));
insert into public.matches select * from jsonb_populate_recordset(null::public.matches,p_matches) on conflict(id) do update set round_number=excluded.round_number,kickoff=excluded.kickoff,home_score=excluded.home_score,away_score=excluded.away_score,official_report_id=excluded.official_report_id,status=excluded.status,venue=excluded.venue,referee=excluded.referee,report_url=excluded.report_url,source_date=excluded.source_date,source_time=excluded.source_time
WHERE (matches.round_number,matches.kickoff,matches.home_score,matches.away_score,matches.official_report_id,matches.status,matches.venue,matches.referee,matches.report_url,matches.source_date,matches.source_time) IS DISTINCT FROM (excluded.round_number,excluded.kickoff,excluded.home_score,excluded.away_score,excluded.official_report_id,excluded.status,excluded.venue,excluded.referee,excluded.report_url,excluded.source_date,excluded.source_time);
insert into public.match_reports select * from jsonb_populate_recordset(null::public.match_reports,p_reports) on conflict(match_id) do update set payload=excluded.payload,source_extracted_at=excluded.source_extracted_at
WHERE (match_reports.payload,match_reports.source_extracted_at) IS DISTINCT FROM (excluded.payload,excluded.source_extracted_at);
return jsonb_build_object('teams',jsonb_array_length(p_teams),'matches',jsonb_array_length(p_matches),'reports',jsonb_array_length(p_reports));
end $function$

;
CREATE OR REPLACE FUNCTION public.import_futgal_league(p_teams jsonb, p_matches jsonb)
 RETURNS jsonb
 LANGUAGE plpgsql
 SET search_path TO ''
AS $function$
begin
  perform pg_advisory_xact_lock(3990553);
  if jsonb_array_length(p_teams) <> 16 or jsonb_array_length(p_matches) <> 240 then raise exception 'Unexpected league size'; end if;
  if exists(select 1 from public.matches m where m.competition_id='2026-2027-liga' and not exists(select 1 from jsonb_populate_recordset(null::public.matches,p_matches) n where n.id=m.id and (m.official_report_id is null or (n.official_report_id=m.official_report_id and n.home_score is not null and n.away_score is not null)))) then raise exception 'Existing match or report would regress'; end if;
  insert into public.teams select * from jsonb_populate_recordset(null::public.teams,p_teams) on conflict(id) do update set name=excluded.name
WHERE (teams.name) IS DISTINCT FROM (excluded.name);
  insert into public.matches select * from jsonb_populate_recordset(null::public.matches,p_matches) on conflict(id) do update set round_number=excluded.round_number, kickoff=excluded.kickoff, home_score=excluded.home_score, away_score=excluded.away_score, official_report_id=excluded.official_report_id,status=excluded.status,venue=excluded.venue,referee=excluded.referee,report_url=excluded.report_url,source_date=excluded.source_date,source_time=excluded.source_time
WHERE (matches.round_number,matches.kickoff,matches.home_score,matches.away_score,matches.official_report_id,matches.status,matches.venue,matches.referee,matches.report_url,matches.source_date,matches.source_time) IS DISTINCT FROM (excluded.round_number,excluded.kickoff,excluded.home_score,excluded.away_score,excluded.official_report_id,excluded.status,excluded.venue,excluded.referee,excluded.report_url,excluded.source_date,excluded.source_time);
  return jsonb_build_object('teams',16,'matches',240);
end $function$

;
CREATE OR REPLACE FUNCTION public.import_futgal_reports(p_rows jsonb)
 RETURNS integer
 LANGUAGE plpgsql
 SET search_path TO ''
AS $function$
declare n integer;
begin
perform pg_advisory_xact_lock(3990553);
n := jsonb_array_length(p_rows);
if n is null or n=0 or n>240 or (select count(distinct match_id) from jsonb_populate_recordset(null::public.match_reports,p_rows))<>n then raise exception 'Invalid report count'; end if;
if exists(select 1 from jsonb_populate_recordset(null::public.match_reports,p_rows) r left join public.matches m on m.id=r.match_id where m.id is null or m.competition_id<>'2026-2027-liga' or r.official_report_id is distinct from m.official_report_id or r.source_extracted_at is null or jsonb_typeof(r.payload) is distinct from 'object') then raise exception 'Invalid report linkage'; end if;
if exists(select 1 from public.match_reports s join jsonb_populate_recordset(null::public.match_reports,p_rows) r using(match_id) where s.source_extracted_at>r.source_extracted_at) then raise exception 'Stale reports'; end if;
insert into public.match_reports select * from jsonb_populate_recordset(null::public.match_reports,p_rows) on conflict(match_id) do update set official_report_id=excluded.official_report_id,payload=excluded.payload,source_extracted_at=excluded.source_extracted_at
WHERE (match_reports.official_report_id,match_reports.payload,match_reports.source_extracted_at) IS DISTINCT FROM (excluded.official_report_id,excluded.payload,excluded.source_extracted_at);
return n;
end $function$

;
CREATE OR REPLACE FUNCTION public.import_futgal_standings(p_rows jsonb)
 RETURNS integer
 LANGUAGE plpgsql
 SET search_path TO ''
AS $function$
BEGIN
    PERFORM pg_advisory_xact_lock(3990553);

    IF jsonb_array_length(p_rows) <> 16
       OR (
           SELECT COUNT(DISTINCT position)
           FROM jsonb_populate_recordset(
               NULL::public.standings, p_rows
           )
       ) <> 16
       OR (
           SELECT COUNT(DISTINCT team_id)
           FROM jsonb_populate_recordset(
               NULL::public.standings, p_rows
           )
       ) <> 16
       OR EXISTS (
           SELECT 1
           FROM jsonb_populate_recordset(
               NULL::public.standings, p_rows
           ) n
           WHERE n.competition_id IS DISTINCT FROM '2026-2027-liga'
              OR n.position NOT BETWEEN 1 AND 16
              OR n.played IS DISTINCT FROM n.wins + n.draws + n.losses
              OR n.goal_difference IS DISTINCT FROM n.goals_for - n.goals_against
       )
    THEN
        RAISE EXCEPTION 'Invalid standings';
    END IF;

    IF EXISTS (
        SELECT 1
        FROM public.standings s
        JOIN jsonb_populate_recordset(
            NULL::public.standings, p_rows
        ) n USING (competition_id, team_id)
        WHERE s.updated_at > n.updated_at
    )
    THEN
        RAISE EXCEPTION 'Stale standings';
    END IF;

    INSERT INTO public.standings
    SELECT *
    FROM jsonb_populate_recordset(
        NULL::public.standings, p_rows
    )
    ON CONFLICT (competition_id, team_id)
    DO UPDATE SET
        position = EXCLUDED.position,
        played = EXCLUDED.played,
        points = EXCLUDED.points,
        updated_at = EXCLUDED.updated_at,
        wins = EXCLUDED.wins,
        draws = EXCLUDED.draws,
        losses = EXCLUDED.losses,
        goals_for = EXCLUDED.goals_for,
        goals_against = EXCLUDED.goals_against,
        goal_difference = EXCLUDED.goal_difference,
        points_adjustment = EXCLUDED.points_adjustment,
        source_round = EXCLUDED.source_round,
        source = EXCLUDED.source
WHERE (standings.position,standings.played,standings.points,standings.updated_at,standings.wins,standings.draws,standings.losses,standings.goals_for,standings.goals_against,standings.goal_difference,standings.points_adjustment,standings.source_round,standings.source) IS DISTINCT FROM (EXCLUDED.position,EXCLUDED.played,EXCLUDED.points,EXCLUDED.updated_at,EXCLUDED.wins,EXCLUDED.draws,EXCLUDED.losses,EXCLUDED.goals_for,EXCLUDED.goals_against,EXCLUDED.goal_difference,EXCLUDED.points_adjustment,EXCLUDED.source_round,EXCLUDED.source);

    RETURN 16;
END;
$function$
;
