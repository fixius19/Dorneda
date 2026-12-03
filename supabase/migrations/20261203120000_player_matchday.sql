begin;
alter table public.match_availability drop constraint match_availability_match_id_player_id_fkey;
alter table public.match_availability add foreign key(match_id) references public.matches(id) on delete cascade, add foreign key(player_id) references public.players(id);
alter table public.squads add column shirt_number smallint check(shirt_number between 1 and 99);
create unique index dorneda_squad_shirt_unique on public.squads(season_id,team_id,shirt_number) where shirt_number is not null;
create or replace function public.validate_dorneda_response() returns trigger language plpgsql set search_path='' as $fn$
begin
if tg_op='UPDATE' then if new.match_id<>old.match_id or new.player_id<>old.player_id then raise exception 'Immutable response identity'; end if; end if;
if not exists(select 1 from public.matches m join public.competitions c on c.id=m.competition_id join public.squads s on s.season_id=c.season_id and s.team_id='3990553' and s.player_id=new.player_id where m.id=new.match_id and '3990553' in(m.home_team_id,m.away_team_id) and m.home_score is null and (m.kickoff is null or m.kickoff>now())) then raise exception 'Response closed or invalid fixture'; end if;
new.updated_at=now(); return new; end;
$fn$;
create function public.limit_dorneda_starters() returns trigger language plpgsql set search_path='' as $fn$
begin
perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended(new.match_id,3990553));
if new.selection='starter' and (select count(*) from public.match_callups where match_id=new.match_id and selection='starter' and player_id<>new.player_id)>=11 then raise exception 'Maximum 11 starters'; end if;
return new; end;
$fn$;
create trigger limit_starters before insert or update on public.match_callups for each row execute function public.limit_dorneda_starters();
create function public.set_dorneda_shirt(p_season text,p_player uuid,p_number smallint) returns void language plpgsql security definer set search_path='' as $fn$
begin
if not public.is_dorneda_staff() then raise exception 'Forbidden' using errcode='42501'; end if;
update public.squads set shirt_number=p_number where season_id=p_season and team_id='3990553' and player_id=p_player;
if not found then raise exception 'Unknown player'; end if;
end;
$fn$;
revoke all on function public.set_dorneda_shirt(text,uuid,smallint) from public,anon,authenticated;
grant execute on function public.set_dorneda_shirt(text,uuid,smallint) to authenticated;
create function public.swap_dorneda_starter(p_match text,p_out uuid,p_in uuid) returns void language plpgsql set search_path='' as $fn$
begin
if not public.is_dorneda_staff() then raise exception 'Forbidden' using errcode='42501'; end if;
perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended(p_match,3990553));
if not exists(select 1 from public.match_callups where match_id=p_match and player_id=p_in and selection in ('called','bench')) then raise exception 'Invalid substitute'; end if;
if p_out is not null then
update public.match_callups set selection='bench' where match_id=p_match and player_id=p_out and selection='starter';
if not found then raise exception 'Invalid starter'; end if;
end if;
update public.match_callups set selection='starter' where match_id=p_match and player_id=p_in;
end;
$fn$;
revoke all on function public.swap_dorneda_starter(text,uuid,uuid) from public,anon,authenticated;
grant execute on function public.swap_dorneda_starter(text,uuid,uuid) to authenticated;
commit;