begin;
create function public.import_futgal_player_stats(p_rows jsonb) returns bigint
language plpgsql security invoker set search_path='' as $$
declare n bigint;
begin
perform pg_advisory_xact_lock(3990553);
if jsonb_typeof(p_rows) is distinct from 'array' then raise exception 'Expected array'; end if;
if jsonb_array_length(p_rows)>50 then raise exception 'Batch too large'; end if;
if exists (
 select 1 from jsonb_populate_recordset(null::public.futgal_player_stats,p_rows) s
 where s.fetched_at is null or s.fetched_at>now()+interval '5 minutes'
 or not exists(select 1 from public.players p join public.squads q on q.player_id=p.id
 join public.competitions c on c.season_id=q.season_id
 where p.futgal_id=s.futgal_id and q.team_id=s.team_id and c.id=s.competition_id)
) then raise exception 'Unverified statistics identity or timestamp'; end if;
insert into public.futgal_player_stats as old
select * from jsonb_populate_recordset(null::public.futgal_player_stats,p_rows)
on conflict(futgal_id,competition_id,team_id) do update set
called_up=excluded.called_up,starts=excluded.starts,bench=excluded.bench,played=excluded.played,
goals=excluded.goals,yellow_cards=excluded.yellow_cards,double_yellow_cards=excluded.double_yellow_cards,
red_cards=excluded.red_cards,fetched_at=excluded.fetched_at
where excluded.fetched_at>old.fetched_at;
get diagnostics n=row_count;
return n;
end $$;
revoke all on function public.import_futgal_player_stats(jsonb) from public,anon,authenticated;
grant execute on function public.import_futgal_player_stats(jsonb) to service_role;
commit;
