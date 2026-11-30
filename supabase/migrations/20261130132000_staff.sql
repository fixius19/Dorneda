begin;
create table public.technical_staff (
 id uuid primary key default gen_random_uuid(),
 season_id text not null references public.seasons,
 team_id text not null references public.teams,
 name text not null,
 normalized_name text not null,
 unique(season_id,team_id,normalized_name)
);
create table public.match_staff (
 match_id text not null references public.matches,
 staff_id uuid not null references public.technical_staff,
 role text not null,
 primary key(match_id,staff_id,role)
);
alter table public.match_events add column staff_id uuid references public.technical_staff;
alter table public.technical_staff enable row level security;
alter table public.match_staff enable row level security;
revoke all on public.technical_staff,public.match_staff from anon,authenticated;
grant select on public.technical_staff,public.match_staff to authenticated;
grant all on public.technical_staff,public.match_staff to service_role;
create policy admin_read on public.technical_staff for select to authenticated using(public.is_dorneda_admin());
create policy admin_read on public.match_staff for select to authenticated using(public.is_dorneda_admin());
create function public.normalize_futgal_staff() returns jsonb language plpgsql security invoker set search_path='' as $$
begin
perform pg_advisory_xact_lock(3990553);
create temporary table dorneda_staff_stage on commit drop as
select r.match_id,x.team_id,c.key as role,trim(c.value) as name,upper(trim(c.value)) as normalized_name
from public.match_reports r join public.matches m on m.id=r.match_id
cross join lateral (values (m.home_team_id,r.payload->'equipo_local'->'cuerpo_tecnico'),(m.away_team_id,r.payload->'equipo_visitante'->'cuerpo_tecnico')) x(team_id,staff)
cross join lateral jsonb_each_text(x.staff) c
where m.competition_id='2026-2027-liga' and upper(trim(c.value)) not in ('NO PRESENTA','');
insert into public.technical_staff(season_id,team_id,name,normalized_name)
select '2026-2027',team_id,min(name),normalized_name from pg_temp.dorneda_staff_stage group by team_id,normalized_name on conflict(season_id,team_id,normalized_name) do nothing;
insert into public.match_staff(match_id,staff_id,role)
select distinct s.match_id,t.id,s.role from pg_temp.dorneda_staff_stage s join public.technical_staff t on t.season_id='2026-2027' and t.team_id=s.team_id and t.normalized_name=s.normalized_name on conflict do nothing;
update public.match_events e set staff_id=t.id
from public.technical_staff t
where e.player_id is null and e.event_type in ('yellow_card','red_card') and t.season_id='2026-2027' and t.team_id=e.team_id and t.normalized_name=upper(trim(e.source_payload->>'jugador'))
and exists(select 1 from public.match_staff ms where ms.match_id=e.match_id and ms.staff_id=t.id);
return jsonb_build_object('assignments',(select count(*) from pg_temp.dorneda_staff_stage),'identities',(select count(distinct (team_id,normalized_name)) from pg_temp.dorneda_staff_stage));
end $$;
revoke all on function public.normalize_futgal_staff() from public,anon,authenticated;
grant execute on function public.normalize_futgal_staff() to service_role;
commit;
