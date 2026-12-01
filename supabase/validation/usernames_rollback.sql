begin;
alter table public.profiles add column username text;
alter table public.profiles add constraint profiles_username_format check (username is null or username ~ '^[a-z0-9_]{3,30}$');
create unique index profiles_username_unique on public.profiles(username) where username is not null;
create function public.update_my_dorneda_profile(p_username text,p_name text) returns void language plpgsql security definer set search_path='' as $fn$
declare v_user uuid:=auth.uid(); v_username text:=lower(trim(p_username));
begin
 if v_user is null or not public.is_dorneda_member() then raise exception 'Forbidden' using errcode='42501'; end if;
 if v_username is null or v_username !~ '^[a-z0-9_]{3,30}$' or p_name is null or length(trim(p_name)) not between 1 and 120 then raise exception 'Invalid profile'; end if;
 insert into public.profiles(id,display_name,username) values(v_user,trim(p_name),v_username)
 on conflict(id) do update set display_name=excluded.display_name,username=excluded.username;
end $fn$;
revoke all on function public.update_my_dorneda_profile(text,text) from public,anon,authenticated;
grant execute on function public.update_my_dorneda_profile(text,text) to authenticated;
do $validation$
declare a uuid; u text:='test_'||substr(replace(gen_random_uuid()::text,'-',''),1,20);
begin
 select user_id into strict a from public.user_roles where role='admin' limit 1;
 if has_function_privilege('anon','public.update_my_dorneda_profile(text,text)','EXECUTE') then raise exception 'Anonymous execution'; end if;
 execute 'set local role authenticated';
 perform set_config('request.jwt.claim.sub',a::text,true);
 perform set_config('request.jwt.claims',json_build_object('sub',a,'role','authenticated')::text,true);
 perform public.update_my_dorneda_profile(upper(u),'ROLLBACK PROFILE');
 if not exists(select 1 from public.profiles where id=a and username=u and display_name='ROLLBACK PROFILE') then raise exception 'Profile update failed'; end if;
 begin perform public.update_my_dorneda_profile('bad name','Test'); raise exception 'Invalid username accepted'; exception when raise_exception then if sqlerrm<>'Invalid profile' then raise; end if; end;
 perform set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000001',true);
 perform set_config('request.jwt.claims','{"sub":"00000000-0000-4000-8000-000000000001","role":"authenticated"}',true);
 begin perform public.update_my_dorneda_profile(u,'Forbidden'); raise exception 'Unassigned update allowed'; exception when insufficient_privilege then null; end;
 execute 'reset role';
end $validation$;
select 'Username profile checks passed' as validation,true as passed;
rollback;
