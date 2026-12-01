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

create function public.is_dorneda_staff() returns boolean language sql stable security definer set search_path='' as $fn$ select exists(select 1 from public.user_roles where user_id=auth.uid() and role in ('admin','staff')); $fn$;
revoke all on function public.is_dorneda_staff() from public,anon,authenticated;
grant execute on function public.is_dorneda_staff() to authenticated;
create or replace function public.admin_add_note(p_player uuid,p_note text) returns uuid language plpgsql security definer set search_path='' as $$
declare v_id uuid;
begin
 if not public.is_dorneda_staff() then raise exception 'Forbidden' using errcode='42501'; end if;
 if p_note is null or length(trim(p_note)) not between 1 and 2000 then raise exception 'Invalid note'; end if;
 if not exists(select 1 from public.squads where player_id=p_player and team_id='3990553' and season_id='2026-2027') then raise exception 'Invalid player'; end if;
 insert into public.player_notes(player_id,note) values(p_player,trim(p_note)) returning id into v_id;
 return v_id;
end $$;
create or replace function public.admin_add_fee(p_player uuid,p_amount numeric,p_paid_on date,p_description text) returns uuid language plpgsql security definer set search_path='' as $$
declare v_id uuid;
begin
 if not public.is_dorneda_staff() then raise exception 'Forbidden' using errcode='42501'; end if;
 if p_amount is null or p_amount<=0 or p_amount>99999999.99 or p_amount<>round(p_amount,2) or length(coalesce(p_description,''))>500 then raise exception 'Invalid fee'; end if;
 if not exists(select 1 from public.squads where player_id=p_player and team_id='3990553' and season_id='2026-2027') then raise exception 'Invalid player'; end if;
 insert into public.player_fees(player_id,season_id,amount,paid_on,description) values(p_player,'2026-2027',p_amount,p_paid_on,p_description) returning id into v_id;
 return v_id;
end $$;
create or replace function public.admin_edit_note(p_id uuid,p_note text) returns void language plpgsql security definer set search_path='' as $fn$
begin
 if not public.is_dorneda_staff() then raise exception 'Forbidden' using errcode='42501'; end if;
 if p_note is null or length(trim(p_note)) not between 1 and 2000 then raise exception 'Invalid note'; end if;
 update public.player_notes n set note=trim(p_note) where n.id=p_id and exists(select 1 from public.squads s where s.player_id=n.player_id and s.team_id='3990553' and s.season_id='2026-2027');
 if not found then raise exception 'Record not found'; end if;
end $fn$;
create or replace function public.admin_edit_fee(p_id uuid,p_amount numeric,p_paid_on date,p_description text) returns void language plpgsql security definer set search_path='' as $fn$
begin
 if not public.is_dorneda_staff() then raise exception 'Forbidden' using errcode='42501'; end if;
 if p_amount is null or p_amount<=0 or p_amount>99999999.99 or p_amount<>round(p_amount,2) or length(coalesce(p_description,''))>500 then raise exception 'Invalid fee'; end if;
 update public.player_fees f set amount=p_amount,paid_on=p_paid_on,description=p_description where f.id=p_id and f.season_id='2026-2027' and exists(select 1 from public.squads s where s.player_id=f.player_id and s.team_id='3990553' and s.season_id=f.season_id);
 if not found then raise exception 'Record not found'; end if;
end $fn$;
create policy staff_read_player_fees on public.player_fees for select to authenticated using(public.is_dorneda_staff());
create policy staff_read_player_notes on public.player_notes for select to authenticated using(public.is_dorneda_staff());
create policy staff_read_admin_audit_log on public.admin_audit_log for select to authenticated using(public.is_dorneda_staff());

commit;
