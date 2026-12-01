begin;
create function public.admin_edit_note(p_id uuid,p_note text) returns void language plpgsql security definer set search_path='' as $fn$
begin
 if not public.is_dorneda_admin() then raise exception 'Forbidden' using errcode='42501'; end if;
 if p_note is null or length(trim(p_note)) not between 1 and 2000 then raise exception 'Invalid note'; end if;
 update public.player_notes n set note=trim(p_note) where n.id=p_id and exists(select 1 from public.squads s where s.player_id=n.player_id and s.team_id='3990553' and s.season_id='2026-2027');
 if not found then raise exception 'Record not found'; end if;
end $fn$;
create function public.admin_delete_note(p_id uuid) returns void language plpgsql security definer set search_path='' as $fn$
begin
 if not public.is_dorneda_admin() then raise exception 'Forbidden' using errcode='42501'; end if;
 delete from public.player_notes n where n.id=p_id and exists(select 1 from public.squads s where s.player_id=n.player_id and s.team_id='3990553' and s.season_id='2026-2027');
 if not found then raise exception 'Record not found'; end if;
end $fn$;
create function public.admin_edit_fee(p_id uuid,p_amount numeric,p_paid_on date,p_description text) returns void language plpgsql security definer set search_path='' as $fn$
begin
 if not public.is_dorneda_admin() then raise exception 'Forbidden' using errcode='42501'; end if;
 if p_amount is null or p_amount<=0 or p_amount>99999999.99 or p_amount<>round(p_amount,2) or length(coalesce(p_description,''))>500 then raise exception 'Invalid fee'; end if;
 update public.player_fees f set amount=p_amount,paid_on=p_paid_on,description=p_description where f.id=p_id and f.season_id='2026-2027' and exists(select 1 from public.squads s where s.player_id=f.player_id and s.team_id='3990553' and s.season_id=f.season_id);
 if not found then raise exception 'Record not found'; end if;
end $fn$;
create function public.admin_delete_fee(p_id uuid) returns void language plpgsql security definer set search_path='' as $fn$
begin
 if not public.is_dorneda_admin() then raise exception 'Forbidden' using errcode='42501'; end if;
 delete from public.player_fees f where f.id=p_id and f.season_id='2026-2027' and exists(select 1 from public.squads s where s.player_id=f.player_id and s.team_id='3990553' and s.season_id=f.season_id);
 if not found then raise exception 'Record not found'; end if;
end $fn$;
revoke all on function public.admin_edit_note(uuid,text),public.admin_delete_note(uuid),public.admin_edit_fee(uuid,numeric,date,text),public.admin_delete_fee(uuid) from public,anon,authenticated;
grant execute on function public.admin_edit_note(uuid,text),public.admin_delete_note(uuid),public.admin_edit_fee(uuid,numeric,date,text),public.admin_delete_fee(uuid) to authenticated;
commit;
