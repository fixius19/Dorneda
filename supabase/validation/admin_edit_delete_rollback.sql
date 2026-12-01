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
do $validation$
declare a uuid; p uuid; n uuid; f uuid;
begin
 select user_id into strict a from public.user_roles where role='admin' limit 1;
 select player_id into strict p from public.squads where team_id='3990553' and season_id='2026-2027' limit 1;
 if has_function_privilege('anon','public.admin_edit_note(uuid,text)','EXECUTE') or has_function_privilege('anon','public.admin_delete_note(uuid)','EXECUTE') or has_function_privilege('anon','public.admin_edit_fee(uuid,numeric,date,text)','EXECUTE') or has_function_privilege('anon','public.admin_delete_fee(uuid)','EXECUTE') then raise exception 'Anonymous access'; end if;
 execute 'set local role authenticated';
 perform set_config('request.jwt.claim.sub',a::text,true);
 perform set_config('request.jwt.claims',json_build_object('sub',a,'role','authenticated')::text,true);
 n:=public.admin_add_note(p,'ROLLBACK TEST');
 f:=public.admin_add_fee(p,1,null,'ROLLBACK TEST');
 perform set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000001',true);
 perform set_config('request.jwt.claims','{"sub":"00000000-0000-4000-8000-000000000001","role":"authenticated"}',true);
 begin perform public.admin_edit_note(n,'Forbidden'); raise exception 'Unauthorized edit note'; exception when insufficient_privilege then null; end;
 begin perform public.admin_delete_note(n); raise exception 'Unauthorized delete note'; exception when insufficient_privilege then null; end;
 begin perform public.admin_edit_fee(f,2,null,'Forbidden'); raise exception 'Unauthorized edit fee'; exception when insufficient_privilege then null; end;
 begin perform public.admin_delete_fee(f); raise exception 'Unauthorized delete fee'; exception when insufficient_privilege then null; end;
 perform set_config('request.jwt.claim.sub',a::text,true);
 perform set_config('request.jwt.claims',json_build_object('sub',a,'role','authenticated')::text,true);
 begin perform public.admin_edit_note(n,''); raise exception 'Unexpected success'; exception when raise_exception then if sqlerrm<>'Invalid note' then raise; end if; end;
 begin perform public.admin_edit_fee(f,-1,null,null); raise exception 'Unexpected success'; exception when raise_exception then if sqlerrm<>'Invalid fee' then raise; end if; end;
 perform public.admin_edit_note(n,'ROLLBACK EDIT');
 if not exists(select 1 from public.player_notes where id=n and note='ROLLBACK EDIT') then raise exception 'Note edit failed'; end if;
 perform public.admin_edit_fee(f,2,current_date,'ROLLBACK EDIT');
 if not exists(select 1 from public.player_fees where id=f and amount=2 and paid_on=current_date and description='ROLLBACK EDIT') then raise exception 'Fee edit failed'; end if;
 perform public.admin_delete_note(n);
 if exists(select 1 from public.player_notes where id=n) then raise exception 'Note delete failed'; end if;
 perform public.admin_delete_fee(f);
 if exists(select 1 from public.player_fees where id=f) then raise exception 'Fee delete failed'; end if;
 execute 'reset role';
end $validation$;
select '11 edit/delete checks passed' as validation,true as passed;
rollback;
