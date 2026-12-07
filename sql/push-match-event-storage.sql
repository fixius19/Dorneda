-- Manual review and rollback validation before installation.
begin;
create table public.push_match_snapshots (
 match_id text primary key references public.matches(id) on delete cascade,
 snapshot jsonb not null check(jsonb_typeof(snapshot)='object'),
 updated_at timestamptz not null default now()
);
create table public.push_match_events (
 id bigint generated always as identity primary key,
 match_id text not null references public.matches(id) on delete cascade,
 category text not null check(category in ('fixture','fixture_change','upcoming','result','callup')),
 revision text not null check(length(revision) between 1 and 2048),
 created_at timestamptz not null default now(),
 expires_at timestamptz not null,
 check(expires_at>created_at),
 unique(match_id,category,revision)
);
alter table public.push_match_snapshots enable row level security;
alter table public.push_match_events enable row level security;
revoke all on public.push_match_snapshots,public.push_match_events from public,anon,authenticated;
grant select,insert,update on public.push_match_snapshots to service_role;
grant select,insert on public.push_match_events to service_role;
revoke all on sequence public.push_match_events_id_seq from public,anon,authenticated;
grant usage on sequence public.push_match_events_id_seq to service_role;
create index push_match_events_expiry_idx on public.push_match_events(expires_at);
commit;
-- No trigger or sender enabled by this script.
-- Consent expansion and atomic snapshot/event processing require separate review.
