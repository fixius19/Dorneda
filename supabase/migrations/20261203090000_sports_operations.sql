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
create policy own_callup on public.match_callups for select to authenticated using(public.is_dorneda_member() and exists(select 1 from public.player_account_links l where l.user_id=(select auth.uid()) and l.player_id=match_callups.player_id));
create policy own_response_read on public.match_availability for select to authenticated using(public.is_dorneda_member() and exists(select 1 from public.player_account_links l where l.user_id=(select auth.uid()) and l.player_id=match_availability.player_id));
create policy own_response_insert on public.match_availability for insert to authenticated with check(public.is_dorneda_member() and exists(select 1 from public.player_account_links l where l.user_id=(select auth.uid()) and l.player_id=match_availability.player_id));
create policy own_response_update on public.match_availability for update to authenticated using(public.is_dorneda_member() and exists(select 1 from public.player_account_links l where l.user_id=(select auth.uid()) and l.player_id=match_availability.player_id)) with check(public.is_dorneda_member() and exists(select 1 from public.player_account_links l where l.user_id=(select auth.uid()) and l.player_id=match_availability.player_id));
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
select p.id,p.display_name::text from public.profiles p join public.user_roles u on u.user_id=p.id where auth.uid() is not null and public.is_dorneda_staff() and u.role in ('viewer','staff','admin') order by p.display_name;
$fn$;
revoke all on function public.dorneda_linkable_accounts() from public,anon,authenticated;
grant execute on function public.dorneda_linkable_accounts() to authenticated;
commit;