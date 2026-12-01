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
 
-- Test with existing administrator and squad member, without creating accounts.
select set_config('dorneda.test_admin',(select user_id::text from public.user_roles where role='admin' limit 1),true);
select set_config('dorneda.test_player',(select player_id::text from public.squads where team_id='3990553' and season_id='2026-2027' limit 1),true);
create temporary table pg_temp.admin_test_results(test text, passed boolean);
grant select,insert on pg_temp.admin_test_results to authenticated;
set local role authenticated;
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000001',true);
select set_config('request.jwt.claims','{"sub":"00000000-0000-4000-8000-000000000001","role":"authenticated"}',true);
do $test$
begin
 begin perform public.admin_add_note(current_setting('dorneda.test_player')::uuid,'ROLLBACK TEST'); raise exception 'Unexpected success'; exception when insufficient_privilege then insert into pg_temp.admin_test_results values('unauthorized_note',true); end;
 begin perform public.admin_add_fee(current_setting('dorneda.test_player')::uuid,1,current_date,'ROLLBACK TEST'); raise exception 'Unexpected success'; exception when insufficient_privilege then insert into pg_temp.admin_test_results values('unauthorized_fee',true); end;
 begin perform public.admin_set_role(current_setting('dorneda.test_admin')::uuid,'viewer'); raise exception 'Unexpected success'; exception when insufficient_privilege then insert into pg_temp.admin_test_results values('unauthorized_role',true); end;
end $test$;
select set_config('request.jwt.claim.sub',current_setting('dorneda.test_admin'),true);
select set_config('request.jwt.claims',json_build_object('sub',current_setting('dorneda.test_admin'),'role','authenticated')::text,true);
do $test$
declare p uuid:=current_setting('dorneda.test_player')::uuid; n uuid; f uuid;
begin
 if not public.is_dorneda_admin() then raise exception 'Admin fixture invalid'; end if;
 n:=public.admin_add_note(p,'ROLLBACK TEST');
 f:=public.admin_add_fee(p,1,current_date,'ROLLBACK TEST');
 insert into pg_temp.admin_test_results values('admin_note',exists(select 1 from public.player_notes where id=n and player_id=p)),('admin_fee',exists(select 1 from public.player_fees where id=f and amount=1));
 begin perform public.admin_set_role(auth.uid(),'viewer'); raise exception 'Unexpected success'; exception when raise_exception then if sqlerrm<>'Cannot change own role' then raise; end if; insert into pg_temp.admin_test_results values('self_role_blocked',true); end;
 begin perform public.admin_add_fee(p,-1,null,null); raise exception 'Unexpected success'; exception when raise_exception then if sqlerrm<>'Invalid fee' then raise; end if; insert into pg_temp.admin_test_results values('negative_fee_blocked',true); end;
 begin perform public.admin_add_note(p,''); raise exception 'Unexpected success'; exception when raise_exception then if sqlerrm<>'Invalid note' then raise; end if; insert into pg_temp.admin_test_results values('empty_note_blocked',true); end;
end $test$;
reset role;
insert into pg_temp.admin_test_results values('anon_rpc_blocked',not has_function_privilege('anon','public.admin_add_note(uuid,text)','EXECUTE') and not has_function_privilege('anon','public.admin_add_fee(uuid,numeric,date,text)','EXECUTE') and not has_function_privilege('anon','public.admin_set_role(uuid,text)','EXECUTE'));
select * from pg_temp.admin_test_results order by test;
rollback;
