-- Manual installation after subscriptions, consents and delivery log.
-- Trusted sender only; event identity and match eligibility must be verified upstream.
begin;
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
commit;
-- Only a true claim permits an attempt; no automatic retry after ambiguous delivery.
