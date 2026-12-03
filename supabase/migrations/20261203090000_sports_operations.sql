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
commit;
