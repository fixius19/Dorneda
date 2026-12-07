begin;
create table public.push_match_category_controls (
 category text primary key check(category in ('fixture','fixture_change','upcoming','result','callup')),
 enabled boolean not null default false
);
insert into public.push_match_category_controls(category) values ('fixture'),('fixture_change'),('upcoming'),('result'),('callup');
alter table public.push_match_category_controls enable row level security;
revoke all on public.push_match_category_controls from public,anon,authenticated;
grant select,update on public.push_match_category_controls to service_role;
create function public.push_match_event_candidates(p_event bigint)
returns table(subscription_id uuid,endpoint text,p256dh text,auth text,role text)
language sql stable security invoker set search_path='' as $$
 select s.id,s.endpoint,s.p256dh,s.auth,r.role
 from public.push_match_events e
 join public.push_match_category_controls ctl on ctl.category=e.category and ctl.enabled
 join public.matches m on m.id=e.match_id
 join public.push_consents c on c.category=e.category
 join public.push_subscriptions s on s.user_id=c.user_id
 join public.user_roles r on r.user_id=c.user_id
 where e.id=p_event and e.expires_at>now()
 and '3990553' in (m.home_team_id,m.away_team_id)
 and (e.category='result' or (m.kickoff>now() and lower(m.status) in ('scheduled','programado')))
 and case e.category
 when 'fixture' then m.source_time is not null and m.source_time<>'' and (e.revision::jsonb->>0)::timestamptz=m.kickoff and (e.revision::jsonb->>1) is not distinct from m.venue
 when 'fixture_change' then m.source_time is not null and m.source_time<>'' and (e.revision::jsonb->>0)::timestamptz=m.kickoff and (e.revision::jsonb->>1) is not distinct from m.venue
 when 'upcoming' then m.source_time is not null and m.source_time<>'' and (e.revision::jsonb->>0)::timestamptz=m.kickoff and m.kickoff<=now()+interval '4 hours'
 when 'result' then lower(m.status) in ('finalizado','finished') and (e.revision::jsonb->>0)::integer=m.home_score and (e.revision::jsonb->>1)::integer=m.away_score
 when 'callup' then true
 else false end
 and (
 (e.category in ('fixture','fixture_change','upcoming','result') and r.role in ('player','staff','admin','club_friend','viewer'))
 or (e.category='callup' and r.role='player' and exists(
 select 1 from public.player_account_links l
 join public.match_callups mc on mc.player_id=l.player_id and mc.match_id=e.match_id
 join public.match_callup_locks ml on ml.match_id=mc.match_id and ml.closed
 where l.user_id=s.user_id and l.player_id::text=e.revision and mc.selection in ('called','starter','bench')
 )))
 order by s.id limit 201
$$;
revoke all on function public.push_match_event_candidates(bigint) from public,anon,authenticated;
grant execute on function public.push_match_event_candidates(bigint) to service_role;
commit;
