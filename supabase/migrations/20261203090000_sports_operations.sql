begin;
create table public.player_account_links(user_id uuid primary key references auth.users on delete cascade, player_id uuid not null unique references public.players);
create table public.match_callups(match_id text references public.matches on delete cascade, player_id uuid references public.players, selection text not null default 'called' check(selection in ('called','starter','bench')), primary key(match_id,player_id));
create table public.match_availability(match_id text, player_id uuid, response text not null check(response in ('available','unavailable','pending')), updated_at timestamptz not null default now(), primary key(match_id,player_id), foreign key(match_id,player_id) references public.match_callups on delete cascade);
create table public.fee_targets(season_id text references public.seasons, player_id uuid references public.players, concept text check(concept in ('Seguro','Club')), amount numeric(10,2) not null check(amount>=0), primary key(season_id,player_id,concept));
do $$ declare t text; begin
foreach t in array array['player_account_links','match_callups','match_availability','fee_targets'] loop
execute format('alter table public.%I enable row level security',t);
execute format('revoke all on public.%I from public,anon,authenticated',t);
execute format('grant select,insert,update,delete on public.%I to authenticated',t);
execute format('create policy staff_manage on public.%I for all to authenticated using (public.is_dorneda_staff()) with check (public.is_dorneda_staff())',t);
end loop;
end $$;
create policy own_link on public.player_account_links for select to authenticated using(user_id=(select auth.uid()) and public.is_dorneda_member());
create policy own_callup on public.match_callups for select to authenticated using(public.is_dorneda_member() and exists(select 1 from public.user_roles ur where ur.user_id=(select auth.uid()) and ur.role='player') and exists(select 1 from public.player_account_links l where l.user_id=(select auth.uid()) and l.player_id=match_callups.player_id));
create policy own_response_read on public.match_availability for select to authenticated using(public.is_dorneda_member() and exists(select 1 from public.user_roles ur where ur.user_id=(select auth.uid()) and ur.role='player') and exists(select 1 from public.player_account_links l where l.user_id=(select auth.uid()) and l.player_id=match_availability.player_id));
create policy own_response_insert on public.match_availability for insert to authenticated with check(public.is_dorneda_member() and exists(select 1 from public.user_roles ur where ur.user_id=(select auth.uid()) and ur.role='player') and exists(select 1 from public.player_account_links l where l.user_id=(select auth.uid()) and l.player_id=match_availability.player_id));
create policy own_response_update on public.match_availability for update to authenticated using(public.is_dorneda_member() and exists(select 1 from public.user_roles ur where ur.user_id=(select auth.uid()) and ur.role='player') and exists(select 1 from public.player_account_links l where l.user_id=(select auth.uid()) and l.player_id=match_availability.player_id)) with check(public.is_dorneda_member() and exists(select 1 from public.user_roles ur where ur.user_id=(select auth.uid()) and ur.role='player') and exists(select 1 from public.player_account_links l where l.user_id=(select auth.uid()) and l.player_id=match_availability.player_id));
create function public.validate_dorneda_callup() returns trigger language plpgsql set search_path='' as $fn$ begin
if not exists(select 1 from public.matches m join public.competitions c on c.id=m.competition_id join public.squads s on s.season_id=c.season_id and s.team_id='3990553' and s.player_id=new.player_id where m.id=new.match_id and '3990553' in (m.home_team_id,m.away_team_id)) then raise exception 'Invalid Dorneda call-up'; end if;
return new; end; $fn$;
create trigger validate_callup before insert or update on public.match_callups for each row execute function public.validate_dorneda_callup();
create function public.validate_dorneda_response() returns trigger language plpgsql set search_path='' as $fn$ begin
if tg_op='UPDATE' then if new.match_id<>old.match_id or new.player_id<>old.player_id then raise exception 'Immutable response identity'; end if; end if;
if not exists(select 1 from public.matches m where m.id=new.match_id and m.home_score is null and (m.kickoff is null or m.kickoff>now())) then raise exception 'Response closed'; end if;
new.updated_at=now(); return new; end; $fn$;
create trigger validate_response before insert or update on public.match_availability for each row execute function public.validate_dorneda_response();
create function public.dorneda_linkable_accounts() returns table(id uuid,display_name text) language sql stable security definer set search_path='' as $fn$
select p.id,p.display_name::text from public.profiles p join public.user_roles u on u.user_id=p.id where auth.uid() is not null and public.is_dorneda_staff() and u.role in ('player','staff','admin') order by p.display_name;
$fn$;
revoke all on function public.dorneda_linkable_accounts() from public,anon,authenticated;
grant execute on function public.dorneda_linkable_accounts() to authenticated;
alter table public.user_roles drop constraint user_roles_role_check;
alter table public.user_roles add constraint user_roles_role_check check(role in ('admin','staff','viewer','player','club_friend'));
CREATE OR REPLACE FUNCTION public.admin_prepare_account_deletion(p_user uuid)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
begin
 perform pg_catalog.pg_advisory_xact_lock(3990554);
 if not public.is_dorneda_admin() or p_user=auth.uid() then raise exception 'Forbidden' using errcode='42501'; end if;
 if exists(select 1 from public.user_roles where user_id=p_user and role='admin') then raise exception 'Forbidden' using errcode='42501'; end if;
 if not exists(select 1 from public.user_roles where user_id=p_user and role in ('staff','viewer','player','club_friend')) and not exists(select 1 from public.dorneda_account_deletions where user_id=p_user) then raise exception 'Account not eligible'; end if;
 insert into public.dorneda_account_deletions(user_id,requested_by) values(p_user,auth.uid()) on conflict do nothing;
 delete from public.user_roles where user_id=p_user;
end $function$
;
CREATE OR REPLACE FUNCTION public.admin_register_account(p_user uuid, p_name text, p_role text)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
begin
 if not public.is_dorneda_admin() then raise exception 'Forbidden' using errcode='42501'; end if;
 perform pg_catalog.pg_advisory_xact_lock(3990554);
 if not public.is_dorneda_admin() then raise exception 'Forbidden' using errcode='42501'; end if;
 if p_role is null or p_role not in ('staff','viewer','player','club_friend') or p_name is null or length(trim(p_name)) not between 1 and 120 then raise exception 'Invalid account'; end if;
 if not exists(select 1 from auth.users where id=p_user) then raise exception 'Unknown account'; end if;
 insert into public.profiles(id,display_name) values(p_user,trim(p_name)) on conflict(id) do update set display_name=excluded.display_name;
 insert into public.user_roles(user_id,role) values(p_user,p_role);
end $function$
;
CREATE OR REPLACE FUNCTION public.admin_restore_account(p_user uuid, p_role text)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
begin
 perform pg_catalog.pg_advisory_xact_lock(3990554);
 if not public.is_dorneda_admin() then raise exception 'Forbidden' using errcode='42501'; end if;
 if p_role is null or p_role not in ('staff','viewer','player','club_friend') then raise exception 'Invalid role'; end if;
 if not exists(select 1 from public.profiles p join auth.users u on u.id=p.id where p.id=p_user) then raise exception 'Unknown account'; end if;
 if exists(select 1 from public.dorneda_account_deletions where user_id=p_user) then raise exception 'Account pending deletion'; end if;
 insert into public.user_roles(user_id,role) values(p_user,p_role);
end $function$
;
CREATE OR REPLACE FUNCTION public.admin_revoke_account(p_user uuid)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
begin
 if not public.is_dorneda_admin() then raise exception 'Forbidden' using errcode='42501'; end if;
 perform pg_catalog.pg_advisory_xact_lock(3990554);
 if not public.is_dorneda_admin() or p_user=auth.uid() then raise exception 'Forbidden' using errcode='42501'; end if;
 delete from public.user_roles where user_id=p_user and role in ('staff','viewer','player','club_friend');
 if not found then raise exception 'Account not eligible'; end if;
end $function$
;
CREATE OR REPLACE FUNCTION public.admin_set_role(p_user uuid, p_role text)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
begin
 if not public.is_dorneda_admin() then raise exception 'Forbidden' using errcode='42501'; end if;
 perform pg_catalog.pg_advisory_xact_lock(3990554);
 if not public.is_dorneda_admin() then raise exception 'Forbidden' using errcode='42501'; end if;
 if p_role is null or p_role not in ('admin','staff','viewer','player','club_friend') then raise exception 'Invalid role'; end if;
 if p_user=auth.uid() then raise exception 'Cannot change own role'; end if;
 if not exists(select 1 from public.user_roles where user_id=p_user) then raise exception 'Unknown assigned user'; end if;
 update public.user_roles set role=p_role where user_id=p_user;
end $function$
;
CREATE OR REPLACE FUNCTION public.is_dorneda_member()
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
 select exists(select 1 from public.user_roles where user_id=auth.uid() and role in ('admin','staff','viewer','player','club_friend'));
$function$
;
create function public.ensure_dorneda_signup_profile() returns trigger language plpgsql security definer set search_path='' as $fn$
begin insert into public.profiles(id) values(new.id) on conflict(id) do nothing; return new; end;
$fn$;
revoke all on function public.ensure_dorneda_signup_profile() from public,anon,authenticated;
create trigger dorneda_signup_profile after insert on auth.users for each row execute function public.ensure_dorneda_signup_profile();
insert into public.profiles(id) select id from auth.users on conflict(id) do nothing;
create or replace function public.update_my_dorneda_profile(p_username text,p_name text) returns void language plpgsql security definer set search_path='' as $fn$
declare v_user uuid:=auth.uid(); v_username text:=lower(trim(p_username));
begin
if v_user is null then raise exception 'Forbidden' using errcode='42501'; end if;
if v_username is null or v_username !~ '^[a-z0-9_]{3,30}$' or p_name is null or length(trim(p_name)) not between 1 and 120 then raise exception 'Invalid profile'; end if;
insert into public.profiles(id,display_name,username) values(v_user,trim(p_name),v_username) on conflict(id) do update set display_name=excluded.display_name,username=excluded.username;
end;
$fn$;
commit;