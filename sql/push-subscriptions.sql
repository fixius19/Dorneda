-- Install only after review; no automatic production migration.
begin;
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
commit;
-- Sender must independently validate endpoint origin, reject redirects and private network destinations, and recheck current recipient role.
