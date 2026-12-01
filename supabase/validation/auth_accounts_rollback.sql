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

do $validation$
declare i integer; u text:='test_'||substr(md5(random()::text),1,20);
begin
 if has_function_privilege('anon','public.resolve_dorneda_login(text)','EXECUTE') or has_function_privilege('authenticated','public.resolve_dorneda_login(text)','EXECUTE') then raise exception 'Login lookup exposed'; end if;
 if has_function_privilege('anon','public.consume_dorneda_login_attempt(text)','EXECUTE') or has_function_privilege('authenticated','public.consume_dorneda_login_attempt(text)','EXECUTE') then raise exception 'Limiter exposed'; end if;
 if has_function_privilege('anon','public.admin_register_account(uuid,text,text)','EXECUTE') or has_function_privilege('anon','public.admin_revoke_account(uuid)','EXECUTE') then raise exception 'Admin RPC exposed'; end if;
 if has_table_privilege('authenticated','public.dorneda_login_limits','SELECT') or has_table_privilege('anon','public.dorneda_login_limits','SELECT') then raise exception 'Counters exposed'; end if;
 for i in 1..3 loop
 if public.consume_dorneda_login_attempt(u) is distinct from true then raise exception 'Allowed attempt rejected'; end if;
 end loop;
 if public.consume_dorneda_login_attempt(u) is distinct from false then raise exception 'Fourth attempt allowed'; end if;
 update public.dorneda_login_limits set window_start=clock_timestamp()-interval '16 minutes' where bucket='user:'||u;
 if public.consume_dorneda_login_attempt(u) is distinct from true then raise exception 'Window did not reset'; end if;
 if public.resolve_dorneda_login(u) is not null then raise exception 'Unknown account resolved'; end if;
end $validation$;
do $roles$
declare a uuid; outsider uuid:=gen_random_uuid(); role_name text;
begin
 select user_id into a from public.user_roles where role='admin' limit 1;
 if a is null then raise exception 'Administrator required for validation'; end if;
 perform set_config('request.jwt.claim.sub',outsider::text,true);
 perform set_config('request.jwt.claims',json_build_object('sub',outsider,'role','authenticated')::text,true);
 begin perform public.admin_register_account(outsider,'Test','viewer'); raise exception 'Unauthorized registration allowed'; exception when insufficient_privilege then null; end;
 begin perform public.admin_revoke_account(a); raise exception 'Unauthorized revocation allowed'; exception when insufficient_privilege then null; end;
 foreach role_name in array array['staff','viewer'] loop
 update public.user_roles set role=role_name where user_id=a;
 perform set_config('request.jwt.claim.sub',a::text,true);
 perform set_config('request.jwt.claims',json_build_object('sub',a,'role','authenticated')::text,true);
 begin perform public.admin_register_account(outsider,'Test','viewer'); raise exception 'Nonadmin registration allowed'; exception when insufficient_privilege then null; end;
 begin perform public.admin_revoke_account(outsider); raise exception 'Nonadmin revocation allowed'; exception when insufficient_privilege then null; end;
 end loop;
 update public.user_roles set role='admin' where user_id=a;
 begin perform public.admin_revoke_account(a); raise exception 'Self revocation allowed'; exception when insufficient_privilege then null; end;
end $roles$;
do $delete_test$
declare a uuid;
begin
 select user_id into a from public.user_roles where role='admin' limit 1;
 perform set_config('request.jwt.claim.sub',a::text,true);
 perform set_config('request.jwt.claims',json_build_object('sub',a,'role','authenticated')::text,true);
 begin perform public.admin_prepare_account_deletion(a); raise exception 'Self deletion allowed'; exception when insufficient_privilege then null; end;
 if has_function_privilege('anon','public.admin_prepare_account_deletion(uuid)','EXECUTE') then raise exception 'Deletion RPC exposed'; end if;
 if has_table_privilege('authenticated','public.dorneda_account_deletions','SELECT') then raise exception 'Deletion records exposed'; end if;
end $delete_test$;
do $restore_test$
declare a uuid; outsider uuid:=gen_random_uuid(); role_name text;
begin
 select user_id into a from public.user_roles where role='admin' limit 1;
 if a is null then raise exception 'Administrator required'; end if;
 if has_function_privilege('anon','public.admin_restore_account(uuid,text)','EXECUTE') then raise exception 'Restore exposed'; end if;
 perform set_config('request.jwt.claim.sub',a::text,true);
 perform set_config('request.jwt.claims',json_build_object('sub',a,'role','authenticated')::text,true);
 foreach role_name in array array['staff','viewer'] loop
 update public.user_roles set role=role_name where user_id=a;
 begin perform public.admin_restore_account(outsider,'viewer'); raise exception 'Unauthorized restore allowed'; exception when insufficient_privilege then null; end;
 end loop;
 update public.user_roles set role='admin' where user_id=a;
 begin perform public.admin_restore_account(a,'viewer'); raise exception 'Duplicate role allowed'; exception when unique_violation then null; end;
end $restore_test$;
select 'Authentication migration checks passed' as validation,true as passed;
rollback;
