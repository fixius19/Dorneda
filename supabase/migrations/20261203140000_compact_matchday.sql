begin;
drop policy staff_manage on public.player_account_links;
create policy staff_read_links on public.player_account_links for select to authenticated using(public.is_dorneda_staff());
create policy admin_manage_links on public.player_account_links for all to authenticated using(public.is_dorneda_admin()) with check(public.is_dorneda_admin());
create function public.validate_player_account_link() returns trigger language plpgsql security definer set search_path='' as $$
begin
if not exists(select 1 from public.user_roles where user_id=new.user_id and role in ('player','staff','admin')) or not exists(select 1 from public.squads where team_id='3990553' and player_id=new.player_id) then raise exception 'Invalid player account link'; end if;
return new;
end $$;
revoke all on function public.validate_player_account_link() from public,anon,authenticated;
create trigger validate_player_account_link before insert or update on public.player_account_links for each row execute function public.validate_player_account_link();
create function public.dorneda_shirt_suggestions(p_season text) returns table(player_id uuid,number integer,uses bigint,conflict boolean) language sql stable set search_path='' as $$
with counts as (select l.player_id,l.dorsal::integer as number,count(*) as uses from public.match_lineups l join public.matches m on m.id=l.match_id join public.competitions c on c.id=m.competition_id join public.squads s on s.player_id=l.player_id and s.season_id=c.season_id and s.team_id=l.team_id where public.is_dorneda_staff() and l.team_id='3990553' and c.season_id=p_season and l.dorsal ~ '^[0-9]{1,2}$' and l.dorsal not in ('0','00') group by l.player_id,l.dorsal::integer), ranked as (select *,row_number() over(partition by player_id order by uses desc,number) as rn from counts), best as (select * from ranked where rn=1) select b.player_id,b.number,b.uses, (exists(select 1 from best x where x.number=b.number and x.player_id<>b.player_id) or exists(select 1 from public.squads s where s.season_id=p_season and s.team_id='3990553' and s.shirt_number=b.number and s.player_id<>b.player_id)) from best b;
$$;
revoke all on function public.dorneda_shirt_suggestions(text) from public,anon,authenticated;
grant execute on function public.dorneda_shirt_suggestions(text) to authenticated;
create function public.import_dorneda_shirts(p_season text) returns integer language plpgsql security definer set search_path='' as $$
declare n integer;
begin
if not public.is_dorneda_staff() then raise exception 'Forbidden' using errcode='42501'; end if;
perform pg_catalog.pg_advisory_xact_lock(3990553);
update public.squads s set shirt_number=b.number from public.dorneda_shirt_suggestions(p_season) b where s.season_id=p_season and s.team_id='3990553' and s.player_id=b.player_id and s.shirt_number is null and not b.conflict;
get diagnostics n=row_count; return n;
end $$;
revoke all on function public.import_dorneda_shirts(text) from public,anon,authenticated;
grant execute on function public.import_dorneda_shirts(text) to authenticated;
commit;