begin;
create table public.futgal_checkpoints (
 id text primary key check(id='2026-2027-liga'),
 payload jsonb not null check(jsonb_typeof(payload)='object' and octet_length(payload::text)<=20000000),
 updated_at timestamptz not null default now()
);
alter table public.futgal_checkpoints enable row level security;
revoke all on public.futgal_checkpoints from public,anon,authenticated;
grant select,insert,update on public.futgal_checkpoints to service_role;
commit;
