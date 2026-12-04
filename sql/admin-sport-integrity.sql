begin;
create function public.admin_sport_integrity()
returns jsonb language plpgsql stable security invoker set search_path='' as $$
declare result jsonb;
begin
 if public.is_dorneda_admin() is distinct from true then raise exception 'Forbidden' using errcode='42501'; end if;
 select coalesce(jsonb_agg(to_jsonb(q)),'[]'::jsonb) into result from (with m as (select * from public.matches where competition_id in ('2026-2027-liga','2026-2027-copa1'))
select competition_id,count(*) as matches,
count(*) filter(where upper(status)='FINALIZADO' and not exists(select 1 from public.match_reports r where r.match_id=m.id)) as missing_reports,
count(*) filter(where upper(status)='FINALIZADO' and (home_score is null or away_score is null)) as missing_scores,
count(*) filter(where home_score is not null and away_score is not null and exists(select 1 from public.match_reports r where r.match_id=m.id) and home_score+away_score<>(select count(*) from public.match_events e where e.match_id=m.id and e.event_type in ('goal','own_goal','penalty_goal'))) as goal_count_mismatch,
(select count(*) from public.match_events e join public.matches x on x.id=e.match_id where x.competition_id=m.competition_id and e.player_id is null and e.staff_id is null) as unidentified_events,
(select count(distinct p.id) from public.players p join public.match_lineups l on l.player_id=p.id join public.matches x on x.id=l.match_id where x.competition_id=m.competition_id and nullif(trim(p.futgal_id),'') is null) as unidentified_players,
(select count(*) from (select p.futgal_id from public.players p join public.match_lineups l on l.player_id=p.id join public.matches x on x.id=l.match_id where x.competition_id=m.competition_id and nullif(trim(p.futgal_id),'') is not null group by p.futgal_id having count(distinct p.id)>1) d) as duplicate_ids
from m group by competition_id) q;
 return result;
end;
$$;
revoke all on function public.admin_sport_integrity() from public,anon,authenticated;
grant execute on function public.admin_sport_integrity() to authenticated;
commit;
