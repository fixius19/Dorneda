begin;
create or replace function public.futgal_stats_targets()
returns table(futgal_id text,report_id text,competition_id text,team_id text,"expectedHeading" text,"expectedTeam" text,"expectedCompetition" text,"expectedSeason" text)
language sql stable security invoker set search_path='' as $$
select p.futgal_id,r.official_report_id,m.competition_id,l.team_id,p.name,t.name,'VETERANOS - PRIMERA GALICIA'::text,s.id
from public.players p
join lateral (
 select ml.* from public.match_lineups ml
 join public.matches mm on mm.id=ml.match_id
 join public.futgal_identity_observations o on o.match_id=ml.match_id and o.player_id=ml.player_id and o.futgal_id=p.futgal_id
 where ml.player_id=p.id and ml.team_id='3990553' and mm.competition_id='2026-2027-liga'
 order by mm.round_number desc,ml.match_id limit 1
) l on true
join public.matches m on m.id=l.match_id
join public.match_reports r on r.match_id=m.id
join public.teams t on t.id=l.team_id
join public.competitions c on c.id=m.competition_id
join public.seasons s on s.id=c.season_id
left join public.futgal_player_stats st on st.futgal_id=p.futgal_id and st.team_id=l.team_id and st.competition_id=m.competition_id
where p.futgal_id is not null
and exists(select 1 from public.review_futgal_identities() v where v.player_id=p.id and v.review_status='candidate')
and (st.fetched_at is null or st.fetched_at<now()-interval '24 hours')
order by st.fetched_at nulls first,p.futgal_id limit 20
$$;
revoke all on function public.futgal_stats_targets() from public,anon,authenticated;
grant execute on function public.futgal_stats_targets() to service_role;
commit;
