begin;
revoke execute on function public.is_dorneda_admin() from public, anon;
grant execute on function public.is_dorneda_admin() to authenticated;
commit;
