begin;
create function public.admin_register_account(p_user uuid,p_name text,p_role text) returns void language plpgsql security definer set search_path='' as $fn$
begin
 if not public.is_dorneda_admin() then raise exception 'Forbidden' using errcode='42501'; end if;
 perform pg_catalog.pg_advisory_xact_lock(3990554);
 if not public.is_dorneda_admin() then raise exception 'Forbidden' using errcode='42501'; end if;
 if p_role is null or p_role not in ('staff','viewer') or p_name is null or length(trim(p_name)) not between 1 and 120 then raise exception 'Invalid account'; end if;
 if not exists(select 1 from auth.users where id=p_user) then raise exception 'Unknown account'; end if;
 insert into public.profiles(id,display_name) values(p_user,trim(p_name));
 insert into public.user_roles(user_id,role) values(p_user,p_role);
end $fn$;
revoke all on function public.admin_register_account(uuid,text,text) from public,anon,authenticated;
grant execute on function public.admin_register_account(uuid,text,text) to authenticated;

create function public.resolve_dorneda_login(p_username text) returns text language sql stable security definer set search_path='' as $fn$
 select u.email::text from public.profiles p join auth.users u on u.id=p.id join public.user_roles r on r.user_id=p.id where p.username=lower(trim(p_username));
$fn$;
revoke all on function public.resolve_dorneda_login(text) from public,anon,authenticated;
grant execute on function public.resolve_dorneda_login(text) to service_role;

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
 on conflict(bucket) do update set window_start=case when b.window_start<=t-interval '15 minutes' then t else b.window_start end, attempts=case when b.window_start<=t-interval '15 minutes' then 1 else least(b.attempts+1,4) end returning attempts into n;
 return n<=3;
end $fn$;
revoke all on function public.consume_dorneda_login_attempt(text) from public,anon,authenticated;
grant execute on function public.consume_dorneda_login_attempt(text) to service_role;

create function public.admin_revoke_account(p_user uuid) returns void language plpgsql security definer set search_path='' as $fn$
begin
 if not public.is_dorneda_admin() then raise exception 'Forbidden' using errcode='42501'; end if;
 perform pg_catalog.pg_advisory_xact_lock(3990554);
 if not public.is_dorneda_admin() or p_user=auth.uid() then raise exception 'Forbidden' using errcode='42501'; end if;
 delete from public.user_roles where user_id=p_user and role in ('staff','viewer');
 if not found then raise exception 'Account not eligible'; end if;
end $fn$;
revoke all on function public.admin_revoke_account(uuid) from public,anon,authenticated;
grant execute on function public.admin_revoke_account(uuid) to authenticated;
create table public.dorneda_account_deletions(user_id uuid primary key, requested_by uuid not null, requested_at timestamptz not null default now());
alter table public.dorneda_account_deletions enable row level security;
revoke all on public.dorneda_account_deletions from public,anon,authenticated;
create function public.admin_prepare_account_deletion(p_user uuid) returns void language plpgsql security definer set search_path='' as $fn$
begin
 perform pg_catalog.pg_advisory_xact_lock(3990554);
 if not public.is_dorneda_admin() or p_user=auth.uid() then raise exception 'Forbidden' using errcode='42501'; end if;
 if exists(select 1 from public.user_roles where user_id=p_user and role='admin') then raise exception 'Forbidden' using errcode='42501'; end if;
 if not exists(select 1 from public.user_roles where user_id=p_user and role in ('staff','viewer')) and not exists(select 1 from public.dorneda_account_deletions where user_id=p_user) then raise exception 'Account not eligible'; end if;
 insert into public.dorneda_account_deletions(user_id,requested_by) values(p_user,auth.uid()) on conflict do nothing;
 delete from public.user_roles where user_id=p_user;
end $fn$;
create function public.prevent_deleted_account_role() returns trigger language plpgsql security definer set search_path='' as $fn$
begin
 perform pg_catalog.pg_advisory_xact_lock(3990554);
 if exists(select 1 from public.dorneda_account_deletions where user_id=new.user_id) then raise exception 'Account pending deletion' using errcode='42501'; end if;
 return new;
end $fn$;
create trigger guard_deleted_account_role before insert or update on public.user_roles for each row execute function public.prevent_deleted_account_role();
revoke all on function public.admin_prepare_account_deletion(uuid),public.prevent_deleted_account_role() from public,anon,authenticated;
grant execute on function public.admin_prepare_account_deletion(uuid) to authenticated;
create function public.admin_restore_account(p_user uuid,p_role text) returns void language plpgsql security definer set search_path='' as $fn$
begin
 perform pg_catalog.pg_advisory_xact_lock(3990554);
 if not public.is_dorneda_admin() then raise exception 'Forbidden' using errcode='42501'; end if;
 if p_role is null or p_role not in ('staff','viewer') then raise exception 'Invalid role'; end if;
 if not exists(select 1 from public.profiles p join auth.users u on u.id=p.id where p.id=p_user) then raise exception 'Unknown account'; end if;
 if exists(select 1 from public.dorneda_account_deletions where user_id=p_user) then raise exception 'Account pending deletion'; end if;
 insert into public.user_roles(user_id,role) values(p_user,p_role);
end $fn$;
revoke all on function public.admin_restore_account(uuid,text) from public,anon,authenticated;
grant execute on function public.admin_restore_account(uuid,text) to authenticated;
commit;
