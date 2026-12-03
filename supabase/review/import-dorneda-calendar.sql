create function public.import_dorneda_calendar(p_rows jsonb)
returns integer language plpgsql security invoker set search_path = '' as $$
declare n integer; changed integer;
begin
 if p_rows is null or jsonb_typeof(p_rows) <> 'array' then raise exception 'Invalid payload'; end if;
 n := jsonb_array_length(p_rows);
 if n < 1 or n > 240 then raise exception 'Invalid batch size'; end if;
 if (select count(distinct x.id) from jsonb_to_recordset(p_rows) as x(id text)) <> n then raise exception 'Duplicate or missing fixture'; end if;
 if (select count(*) from jsonb_to_recordset(p_rows) as x(id text,round_number integer,home_team_id text,away_team_id text)
 join public.matches m on m.id=x.id and m.competition_id='2026-2027-liga' and m.round_number=x.round_number and m.home_team_id=x.home_team_id and m.away_team_id=x.away_team_id) <> n then raise exception 'Fixture identity mismatch'; end if;
 update public.matches m set
 kickoff=coalesce(x.kickoff,m.kickoff),
 source_date=case when x.kickoff is not null then x.source_date else m.source_date end,
 source_time=case when x.kickoff is not null then x.source_time else m.source_time end,
 venue=coalesce(nullif(btrim(x.venue),''),m.venue)
 from jsonb_to_recordset(p_rows) as x(id text,round_number integer,home_team_id text,away_team_id text,kickoff timestamptz,source_date text,source_time text,venue text)
 where m.id=x.id and m.competition_id='2026-2027-liga' and m.round_number=x.round_number and m.home_team_id=x.home_team_id and m.away_team_id=x.away_team_id
 and m.home_score is null and m.away_score is null and m.official_report_id is null
 and (m.kickoff,m.source_date,m.source_time,m.venue) is distinct from (coalesce(x.kickoff,m.kickoff),case when x.kickoff is not null then x.source_date else m.source_date end,case when x.kickoff is not null then x.source_time else m.source_time end,coalesce(nullif(btrim(x.venue),''),m.venue));
 get diagnostics changed = row_count;
 return changed;
end;
$$;
revoke all on function public.import_dorneda_calendar(jsonb) from public,anon,authenticated;
grant execute on function public.import_dorneda_calendar(jsonb) to service_role;
