begin;

create table public.dorneda_live_refresh_claims (
 match_id text not null references public.matches(id) on delete cascade,
 offset_minutes smallint not null check (offset_minutes in (45,50,55,120,125,130,135,140,145)),
 claimed_at timestamptz not null default clock_timestamp(),
 primary key (match_id,offset_minutes)
);
alter table public.dorneda_live_refresh_claims enable row level security;
revoke all on public.dorneda_live_refresh_claims from public,anon,authenticated;
grant all on public.dorneda_live_refresh_claims to service_role;

create function public.claim_dorneda_live_refresh(p_match_id text,p_offset_minutes smallint)
returns boolean
language plpgsql
security invoker
set search_path=''
as $$
begin
 if p_offset_minutes not in (45,50,55,120,125,130,135,140,145) then
  raise exception 'Invalid refresh slot';
 end if;
 insert into public.dorneda_live_refresh_claims(match_id,offset_minutes)
 values(p_match_id,p_offset_minutes)
 on conflict(match_id,offset_minutes) do nothing;
 return found;
end;
$$;
revoke all on function public.claim_dorneda_live_refresh(text,smallint) from public,anon,authenticated;
grant execute on function public.claim_dorneda_live_refresh(text,smallint) to service_role;

commit;
