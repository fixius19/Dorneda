begin;
create table public.dorneda_login_limits (
 bucket text primary key,
 window_start timestamptz not null,
 attempts integer not null check(attempts>0)
);
alter table public.dorneda_login_limits enable row level security;
revoke all on public.dorneda_login_limits from public,anon,authenticated;
create function public.consume_dorneda_login_attempt(p_username text) returns boolean language plpgsql security definer set search_path='' as $fn$
declare n integer; t timestamptz:=clock_timestamp();
begin
 if p_username is null or p_username !~ '^[a-z0-9_]{3,30}$' then return false; end if;
 -- Global ceiling bounds storage and total traffic; per-account ceiling bounds guessing.
 insert into public.dorneda_login_limits as b values ('global',t,1)
 on conflict(bucket) do update set window_start=case when b.window_start<=t-interval '1 minute' then t else b.window_start end, attempts=case when b.window_start<=t-interval '1 minute' then 1 else least(b.attempts+1,121) end returning attempts into n;
 if n>120 then return false; end if;
 delete from public.dorneda_login_limits where window_start<t-interval '1 day' and bucket<>'global';
 insert into public.dorneda_login_limits as b values ('user:'||p_username,t,1)
 on conflict(bucket) do update set window_start=case when b.window_start<=t-interval '15 minutes' then t else b.window_start end, attempts=case when b.window_start<=t-interval '15 minutes' then 1 else least(b.attempts+1,11) end returning attempts into n;
 return n<=10;
end $fn$;
revoke all on function public.consume_dorneda_login_attempt(text) from public,anon,authenticated;
grant execute on function public.consume_dorneda_login_attempt(text) to service_role;
commit;
