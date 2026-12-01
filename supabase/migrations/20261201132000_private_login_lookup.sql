begin;
create function public.resolve_dorneda_login(p_username text) returns text language sql stable security definer set search_path='' as $fn$
 select u.email::text from public.profiles p join auth.users u on u.id=p.id join public.user_roles r on r.user_id=p.id where p.username=lower(trim(p_username));
$fn$;
revoke all on function public.resolve_dorneda_login(text) from public,anon,authenticated;
grant execute on function public.resolve_dorneda_login(text) to service_role;
commit;
