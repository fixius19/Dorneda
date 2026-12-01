begin;
create function public.is_dorneda_member() returns boolean language sql stable security definer set search_path='' as $fn$
 select exists(select 1 from public.user_roles where user_id=auth.uid() and role in ('admin','staff','viewer'));
$fn$;
revoke all on function public.is_dorneda_member() from public,anon,authenticated;
grant execute on function public.is_dorneda_member() to authenticated;
create policy dorneda_squad_member_read on public.squads for select to authenticated using(public.is_dorneda_member());
create policy dorneda_player_member_read on public.players for select to authenticated using(public.is_dorneda_member());
create policy dorneda_lineup_member_read on public.match_lineups for select to authenticated using(public.is_dorneda_member());
create policy dorneda_event_member_read on public.match_events for select to authenticated using(public.is_dorneda_member());
create policy dorneda_stats_member_read on public.futgal_player_stats for select to authenticated using(public.is_dorneda_member());
grant select on public.squads,public.players,public.match_lineups,public.match_events,public.futgal_player_stats to authenticated;
commit;
