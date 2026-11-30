begin;
alter table public.standings add column wins integer check(wins>=0), add column draws integer check(draws>=0), add column losses integer check(losses>=0), add column goals_for integer check(goals_for>=0), add column goals_against integer check(goals_against>=0), add column goal_difference integer, add column points_adjustment integer, add column source_round integer, add column source text;
create function public.import_futgal_standings(p_rows jsonb) returns integer language plpgsql security invoker set search_path='' as $$
begin
perform pg_advisory_xact_lock(3990553);
if jsonb_array_length(p_rows)<>16 or (select count(distinct position) from jsonb_populate_recordset(null::public.standings,p_rows))<>16 or exists(select 1 from jsonb_populate_recordset(null::public.standings,p_rows) n where n.competition_id is distinct from '2026-2027-liga' or n.position not between 1 and 16 or n.played is distinct from n.wins+n.draws+n.losses or n.goal_difference is distinct from n.goals_for-n.goals_against) then raise exception 'Invalid standings'; end if;
if exists(select 1 from public.standings s join jsonb_populate_recordset(null::public.standings,p_rows) n using(competition_id,team_id) where s.updated_at>n.updated_at) then raise exception 'Stale standings'; end if;
insert into public.standings select * from jsonb_populate_recordset(null::public.standings,p_rows) on conflict(competition_id,team_id) do update set position=excluded.position,played=excluded.played,points=excluded.points,updated_at=excluded.updated_at,wins=excluded.wins,draws=excluded.draws,losses=excluded.losses,goals_for=excluded.goals_for,goals_against=excluded.goals_against,goal_difference=excluded.goal_difference,points_adjustment=excluded.points_adjustment,source_round=excluded.source_round,source=excluded.source;
return 16;
end $$;
revoke all on function public.import_futgal_standings(jsonb) from public,anon,authenticated;
grant execute on function public.import_futgal_standings(jsonb) to service_role;
commit;
