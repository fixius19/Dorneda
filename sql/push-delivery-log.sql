-- Manual installation after push-subscriptions.sql and validation.
-- event_key: SHA-256 of a canonical trusted event identity and revision.
-- Claim via INSERT ... ON CONFLICT DO NOTHING RETURNING event_key before sending.
-- At-most-once attempt: ambiguous failures are not automatically retried.
-- Do not prune entries until the source event can no longer be replayed.
begin;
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
commit;
