create table public.scouting_notes(team_id text not null references public.teams(id),season_id text not null references public.seasons(id),body text not null check(length(body)<=12000),updated_at timestamptz not null default now(),primary key(team_id,season_id));
alter table public.scouting_notes enable row level security;
revoke all on public.scouting_notes from public,anon,authenticated;
grant select,insert,update,delete on public.scouting_notes to authenticated;
create policy scouting_read on public.scouting_notes for select to authenticated using ((select public.is_dorneda_staff()));
create policy scouting_insert on public.scouting_notes for insert to authenticated with check ((select public.is_dorneda_staff()));
create policy scouting_update on public.scouting_notes for update to authenticated using ((select public.is_dorneda_staff())) with check ((select public.is_dorneda_staff()));
create policy scouting_delete on public.scouting_notes for delete to authenticated using ((select public.is_dorneda_admin()));
create function public.scouting_snapshot(p_season text) returns jsonb language plpgsql stable security invoker set search_path='' as $$
begin
if not public.is_dorneda_staff() then raise exception 'Forbidden' using errcode='42501'; end if;
return (with m as (select x.* from public.matches x join public.competitions c on c.id=x.competition_id where c.season_id=p_season)
select jsonb_build_object('matches',(select coalesce(jsonb_agg(to_jsonb(m)),'[]') from m),'reports',(select coalesce(jsonb_agg(r.match_id),'[]') from public.match_reports r join m on m.id=r.match_id),'lineups',(select coalesce(jsonb_agg(jsonb_build_object('match_id',l.match_id,'team_id',l.team_id,'player_id',l.player_id,'starter',l.starter,'name',p.name)),'[]') from public.match_lineups l join m on m.id=l.match_id join public.players p on p.id=l.player_id),'events',(select coalesce(jsonb_agg(jsonb_build_object('match_id',e.match_id,'team_id',e.team_id,'player_id',e.player_id,'event_type',e.event_type,'minute',e.minute,'minute_raw',e.minute_raw,'source_key',e.source_key)),'[]') from public.match_events e join m on m.id=e.match_id)));
end $$;
revoke all on function public.scouting_snapshot(text) from public,anon,authenticated;
grant execute on function public.scouting_snapshot(text) to authenticated;