begin;
create function dorneda_private.own_published_callup(p_match text,p_player uuid)
returns boolean language sql stable security definer set search_path='' as $$
 select auth.uid() is not null and exists(
 select 1 from public.user_roles r
 join public.player_account_links l on l.user_id=r.user_id
 join public.match_callup_locks k on k.match_id=p_match and k.closed
 where r.user_id=auth.uid() and r.role='player' and l.player_id=p_player)
$$;
revoke all on function dorneda_private.own_published_callup(text,uuid) from public,anon,authenticated;
grant execute on function dorneda_private.own_published_callup(text,uuid) to authenticated;
alter policy own_callup on public.match_callups using (public.is_dorneda_member() and dorneda_private.own_published_callup(match_id,player_id));
commit;
