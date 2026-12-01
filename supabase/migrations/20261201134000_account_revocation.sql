begin;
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
commit;
