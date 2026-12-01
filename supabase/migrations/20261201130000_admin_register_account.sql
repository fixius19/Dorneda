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
commit;
