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
commit;
