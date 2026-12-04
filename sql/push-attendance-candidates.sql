-- Manual installation after push subscriptions and consent tables.
-- Initial supported event: attendance reminder within 48 hours of kickoff.
begin;
create function public.push_attendance_candidates(p_match text)
returns table(id uuid,endpoint text,p256dh text,auth text,role text)
language sql stable security invoker set search_path='' as $$
 select s.id,s.endpoint,s.p256dh,s.auth,r.role
 from public.push_subscriptions s
 join public.user_roles r on r.user_id=s.user_id and r.role='player'
 join public.push_consents c on c.user_id=s.user_id and c.category='attendance'
 where exists(select 1 from public.matches m where m.id=p_match
 and '3990553' in (m.home_team_id,m.away_team_id)
 and m.kickoff>now() and m.kickoff<=now()+interval '48 hours'
 and m.home_score is null and m.away_score is null
 and lower(m.status) in ('scheduled','programado'))
 and exists(select 1 from public.player_account_links l where l.user_id=s.user_id
 and not exists(select 1 from public.match_availability a where a.match_id=p_match and a.player_id=l.player_id and a.response in ('available','unavailable')))
 order by s.id limit 201
$$;
revoke all on function public.push_attendance_candidates(text) from public,anon,authenticated;
grant execute on function public.push_attendance_candidates(text) to service_role;
commit;
