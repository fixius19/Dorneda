-- Review only. A short atomic reservation bridges GitHub dispatch visibility delay.
create table public.futgal_dispatch_guard (
 id boolean primary key default true check(id),
 reserved_until timestamptz not null
);
alter table public.futgal_dispatch_guard enable row level security;
revoke all on public.futgal_dispatch_guard from public, anon, authenticated;
grant select,insert,update on public.futgal_dispatch_guard to service_role;
create function public.reserve_futgal_dispatch() returns boolean
language plpgsql security invoker set search_path = '' as $$
begin
 insert into public.futgal_dispatch_guard(id,reserved_until)
 values(true,clock_timestamp()+interval '2 minutes')
 on conflict(id) do update set reserved_until=excluded.reserved_until
 where public.futgal_dispatch_guard.reserved_until <= clock_timestamp();
 return found;
end;
$$;
revoke all on function public.reserve_futgal_dispatch() from public,anon,authenticated;
grant execute on function public.reserve_futgal_dispatch() to service_role;
