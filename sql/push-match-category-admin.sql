begin;
grant select on public.push_match_category_controls to authenticated;
grant update(enabled) on public.push_match_category_controls to authenticated;
create policy push_category_admin_read on public.push_match_category_controls for select to authenticated using ((select public.is_dorneda_admin()));
create policy push_category_admin_update on public.push_match_category_controls for update to authenticated using ((select public.is_dorneda_admin())) with check ((select public.is_dorneda_admin()));
commit;
