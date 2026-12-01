begin;
create function public.admin_set_role(p_user uuid,p_role text) returns void language plpgsql security definer set search_path='' as $$
begin
 if not public.is_dorneda_admin() then raise exception 'Forbidden' using errcode='42501'; end if;
 perform pg_catalog.pg_advisory_xact_lock(3990554);
 if not public.is_dorneda_admin() then raise exception 'Forbidden' using errcode='42501'; end if;
 if p_role is null or p_role not in ('admin','staff','viewer') then raise exception 'Invalid role'; end if;
 if p_user=auth.uid() then raise exception 'Cannot change own role'; end if;
 if not exists(select 1 from public.user_roles where user_id=p_user) then raise exception 'Unknown assigned user'; end if;
 update public.user_roles set role=p_role where user_id=p_user;
end $$;
create function public.admin_add_note(p_player uuid,p_note text) returns uuid language plpgsql security definer set search_path='' as $$
declare v_id uuid;
begin
 if not public.is_dorneda_admin() then raise exception 'Forbidden' using errcode='42501'; end if;
 if p_note is null or length(trim(p_note)) not between 1 and 2000 then raise exception 'Invalid note'; end if;
 if not exists(select 1 from public.squads where player_id=p_player and team_id='3990553' and season_id='2026-2027') then raise exception 'Invalid player'; end if;
 insert into public.player_notes(player_id,note) values(p_player,trim(p_note)) returning id into v_id;
 return v_id;
end $$;
create function public.admin_add_fee(p_player uuid,p_amount numeric,p_paid_on date,p_description text) returns uuid language plpgsql security definer set search_path='' as $$
declare v_id uuid;
begin
 if not public.is_dorneda_admin() then raise exception 'Forbidden' using errcode='42501'; end if;
 if p_amount is null or p_amount<=0 or p_amount>99999999.99 or p_amount<>round(p_amount,2) or length(coalesce(p_description,''))>500 then raise exception 'Invalid fee'; end if;
 if not exists(select 1 from public.squads where player_id=p_player and team_id='3990553' and season_id='2026-2027') then raise exception 'Invalid player'; end if;
 insert into public.player_fees(player_id,season_id,amount,paid_on,description) values(p_player,'2026-2027',p_amount,p_paid_on,p_description) returning id into v_id;
 return v_id;
end $$;
revoke all on function public.admin_set_role(uuid,text),public.admin_add_note(uuid,text),public.admin_add_fee(uuid,numeric,date,text) from public,anon,authenticated;
grant execute on function public.admin_set_role(uuid,text),public.admin_add_note(uuid,text),public.admin_add_fee(uuid,numeric,date,text) to authenticated;
commit;
