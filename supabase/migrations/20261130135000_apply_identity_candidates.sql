begin;
create function public.collect_futgal_identity_observations() returns bigint
language plpgsql security invoker set search_path='' as $$
declare n bigint;
begin
perform pg_advisory_xact_lock(3990553);
insert into public.futgal_identity_observations(match_id,player_id,futgal_id)
select distinct r.match_id,l.player_id,j.item->>'futgal_id'
from public.match_reports r join public.matches m on m.id=r.match_id
cross join lateral (values
(m.home_team_id,true,r.payload->'equipo_local'->'titulares'),
(m.home_team_id,false,r.payload->'equipo_local'->'suplentes'),
(m.away_team_id,true,r.payload->'equipo_visitante'->'titulares'),
(m.away_team_id,false,r.payload->'equipo_visitante'->'suplentes')) x(team_id,starter,items)
cross join lateral jsonb_array_elements(coalesce(x.items,'[]'::jsonb)) j(item)
join public.match_lineups l on l.match_id=r.match_id and l.team_id=x.team_id and l.starter=x.starter and l.dorsal=j.item->>'dorsal'
join public.players p on p.id=l.player_id and upper(trim(p.name))=upper(trim(j.item->>'jugador'))
where j.item->>'futgal_id' ~ '^[0-9]+$'
on conflict do nothing;
get diagnostics n=row_count;
return n;
end $$;
create function public.link_futgal_identity_candidates() returns bigint
language plpgsql security invoker set search_path='' as $$
declare n bigint;
begin
perform pg_advisory_xact_lock(3990553);
update public.players p set futgal_id=r.observed_ids[1]
from public.review_futgal_identities() r
where p.id=r.player_id and p.futgal_id is null and r.review_status='candidate'
and (select count(distinct o.match_id) from public.futgal_identity_observations o where o.player_id=p.id and o.futgal_id=r.observed_ids[1])>=2;
get diagnostics n=row_count;
return n;
end $$;
revoke all on function public.collect_futgal_identity_observations(),public.link_futgal_identity_candidates() from public,anon,authenticated;
grant execute on function public.collect_futgal_identity_observations(),public.link_futgal_identity_candidates() to service_role;
commit;
