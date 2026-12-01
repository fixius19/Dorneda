begin;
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
