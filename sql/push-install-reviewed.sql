begin;
-- Install only after review; no automatic production migration.

create table public.push_subscriptions (
 id uuid primary key default gen_random_uuid(),
 user_id uuid not null references auth.users(id) on delete cascade,
 endpoint text not null unique check (length(endpoint) between 9 and 2048 and endpoint like 'https://%'),
 p256dh text not null check (p256dh ~ '^[A-Za-z0-9_-]{87}$'),
 auth text not null check (auth ~ '^[A-Za-z0-9_-]{22}$'),
 created_at timestamptz not null default now(),
 updated_at timestamptz not null default now()
);
create index push_subscriptions_user_idx on public.push_subscriptions(user_id);
alter table public.push_subscriptions enable row level security;
revoke all on public.push_subscriptions from public,anon,authenticated;
grant select,insert,delete on public.push_subscriptions to authenticated;
grant select,insert,update,delete on public.push_subscriptions to service_role;
create policy push_own_select on public.push_subscriptions for select to authenticated using ((select auth.uid())=user_id);
create policy push_own_insert on public.push_subscriptions for insert to authenticated with check ((select auth.uid())=user_id and exists(select 1 from public.user_roles r where r.user_id=(select auth.uid()) and r.role in ('player','staff','admin','club_friend','viewer')));
create policy push_own_delete on public.push_subscriptions for delete to authenticated using ((select auth.uid())=user_id);

-- Sender must independently validate endpoint origin, reject redirects and private network destinations, and recheck current recipient role.

-- Manual installation only. Absence of a row means no consent.

create table public.push_consents (
 user_id uuid not null references auth.users(id) on delete cascade,
 category text not null check(category in ('fixture','upcoming','callup','attendance','staff','sync')),
 primary key(user_id,category)
);
alter table public.push_consents enable row level security;
revoke all on public.push_consents from public,anon,authenticated;
grant select,insert,delete on public.push_consents to authenticated;
grant select on public.push_consents to service_role;
create policy consent_own_read on public.push_consents for select to authenticated using ((select auth.uid())=user_id);
create policy consent_own_delete on public.push_consents for delete to authenticated using ((select auth.uid())=user_id);
create policy consent_own_insert on public.push_consents for insert to authenticated with check (
 (select auth.uid())=user_id and exists (
 select 1 from public.user_roles r where r.user_id=(select auth.uid()) and (
 (category in ('fixture','upcoming') and r.role in ('player','staff','admin','club_friend','viewer'))
 or (category in ('callup','attendance') and r.role='player')
 or (category='staff' and r.role in ('staff','admin'))
 or (category='sync' and r.role='admin')
 )));

-- Sender must join current consent and current role on every attempt.

-- Manual installation after push-subscriptions.sql and validation.
-- event_key: SHA-256 of a canonical trusted event identity and revision.
-- Claim via INSERT ... ON CONFLICT DO NOTHING RETURNING event_key before sending.
-- At-most-once attempt: ambiguous failures are not automatically retried.
-- Do not prune entries until the source event can no longer be replayed.

create table public.push_delivery_log (
 event_key text not null check(event_key ~ '^[a-f0-9]{64}$'),
 subscription_id uuid not null references public.push_subscriptions(id) on delete cascade,
 claimed_at timestamptz not null default now(),
 primary key(event_key,subscription_id)
);
alter table public.push_delivery_log enable row level security;
revoke all on public.push_delivery_log from public,anon,authenticated;
grant select,insert,delete on public.push_delivery_log to service_role;
create index push_delivery_log_claimed_idx on public.push_delivery_log(claimed_at);
create index push_delivery_log_subscription_idx on public.push_delivery_log(subscription_id);


-- Manual installation after subscriptions, consents and delivery log.
-- Trusted sender only; event identity and match eligibility must be verified upstream.

alter table public.push_delivery_log add column category text check(category in ('fixture','upcoming','callup','attendance','staff','sync'));
alter table public.push_delivery_log add column match_id text;
alter table public.push_delivery_log add column account_id uuid references auth.users(id) on delete cascade;
create index push_delivery_account_time_idx on public.push_delivery_log(account_id,claimed_at);
create function public.claim_push_attempt(p_subscription uuid,p_event text,p_category text,p_match text default null)
returns boolean language plpgsql security invoker set search_path='' as $$
declare u uuid; r text; n integer; t timestamptz;
begin
 if p_event is null or p_event !~ '^[a-f0-9]{64}$' or p_category is null or p_category not in ('fixture','upcoming','callup','attendance','staff','sync') then return false; end if;
 select user_id into u from public.push_subscriptions where id=p_subscription;
 if u is null then return false; end if;
 perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended('dorneda-push:'||u::text,0));
 t:=pg_catalog.clock_timestamp();
 select ur.role into r from public.user_roles ur join public.push_subscriptions s on s.user_id=ur.user_id join public.push_consents c on c.user_id=ur.user_id and c.category=p_category where s.id=p_subscription and s.user_id=u;
 if r is null or not ((p_category in ('fixture','upcoming') and r in ('player','staff','admin','club_friend','viewer')) or (p_category in ('callup','attendance') and r='player') or (p_category='staff' and r in ('staff','admin')) or (p_category='sync' and r='admin')) then return false; end if;
 if (select count(*) from public.push_delivery_log where subscription_id=p_subscription and claimed_at>t-interval '24 hours')>=5 then return false; end if;
 if p_category='attendance' and (p_match is null or p_match='' or exists(select 1 from public.push_delivery_log where account_id=u and category='attendance' and match_id=p_match and claimed_at>t-interval '24 hours')) then return false; end if;
 insert into public.push_delivery_log(event_key,subscription_id,claimed_at,category,match_id,account_id) values(p_event,p_subscription,t,p_category,p_match,u) on conflict do nothing;
 get diagnostics n=row_count;
 return n=1;
end $$;
revoke all on function public.claim_push_attempt(uuid,text,text,text) from public,anon,authenticated;
grant execute on function public.claim_push_attempt(uuid,text,text,text) to service_role;

-- Only a true claim permits an attempt; no automatic retry after ambiguous delivery.

-- Manual installation after push subscriptions and consent tables.
-- Initial supported event: attendance reminder within 48 hours of kickoff.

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


-- Install after push-attendance-candidates and push-atomic-claim.

create function public.claim_attendance_push(p_subscription uuid,p_event text,p_match text)
returns boolean language plpgsql security invoker set search_path='' as $$
begin
 if not exists(select 1 from public.push_attendance_candidates(p_match) c where c.id=p_subscription) then return false; end if;
 return public.claim_push_attempt(p_subscription,p_event,'attendance',p_match);
end $$;
revoke all on function public.claim_attendance_push(uuid,text,text) from public,anon,authenticated;
grant execute on function public.claim_attendance_push(uuid,text,text) to service_role;


commit;
