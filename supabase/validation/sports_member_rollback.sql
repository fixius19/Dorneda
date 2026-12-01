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
do $validation$
declare a uuid; expected bigint[];
begin
 select user_id into strict a from public.user_roles where role='admin' limit 1;
 select array[(select count(*) from public.squads),(select count(*) from public.players),(select count(*) from public.match_lineups),(select count(*) from public.match_events),(select count(*) from public.futgal_player_stats)] into expected;
 if exists(select 1 from unnest(array['squads','players','match_lineups','match_events','futgal_player_stats']) t(n) where has_table_privilege('anon','public.'||n,'SELECT') or has_table_privilege('authenticated','public.'||n,'INSERT') or has_table_privilege('authenticated','public.'||n,'UPDATE') or has_table_privilege('authenticated','public.'||n,'DELETE')) then raise exception 'Unexpected sports grants'; end if;
 foreach a in array array[a] loop
 update public.user_roles set role='staff' where user_id=a;
 execute 'set local role authenticated';
 perform set_config('request.jwt.claim.sub',a::text,true);
 perform set_config('request.jwt.claims',json_build_object('sub',a,'role','authenticated')::text,true);
 if not public.is_dorneda_member() or public.is_dorneda_admin() then raise exception 'Staff role mismatch'; end if;
 if array[(select count(*) from public.squads),(select count(*) from public.players),(select count(*) from public.match_lineups),(select count(*) from public.match_events),(select count(*) from public.futgal_player_stats)]<>expected then raise exception 'Sports visibility mismatch'; end if;
 if exists(select 1 from public.player_notes) or exists(select 1 from public.player_fees) or exists(select 1 from public.admin_audit_log) then raise exception 'Private visibility'; end if;
 execute 'reset role';
 update public.user_roles set role='viewer' where user_id=a;
 execute 'set local role authenticated';
 if not public.is_dorneda_member() or public.is_dorneda_admin() then raise exception 'Viewer role mismatch'; end if;
 if array[(select count(*) from public.squads),(select count(*) from public.players),(select count(*) from public.match_lineups),(select count(*) from public.match_events),(select count(*) from public.futgal_player_stats)]<>expected then raise exception 'Viewer visibility mismatch'; end if;
 if exists(select 1 from public.player_notes) or exists(select 1 from public.player_fees) or exists(select 1 from public.admin_audit_log) then raise exception 'Private visibility'; end if;
 perform set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000001',true);
 perform set_config('request.jwt.claims','{"sub":"00000000-0000-4000-8000-000000000001","role":"authenticated"}',true);
 if public.is_dorneda_member() or exists(select 1 from public.squads) or exists(select 1 from public.players) or exists(select 1 from public.match_lineups) or exists(select 1 from public.match_events) or exists(select 1 from public.futgal_player_stats) then raise exception 'Unassigned visibility'; end if;
 execute 'reset role';
 end loop;
end $validation$;
select 'Sports member checks passed' as validation,true as passed;
rollback;
