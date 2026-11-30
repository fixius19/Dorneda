begin;
create function public.review_futgal_identities()
returns table(player_id uuid, observed_ids text[], review_status text)
language sql stable security invoker set search_path='' as $$
with observations as (
 select o.player_id, array_agg(distinct o.futgal_id order by o.futgal_id) ids
 from public.futgal_identity_observations o
 join public.match_lineups l on l.match_id=o.match_id and l.player_id=o.player_id
 group by o.player_id
), collisions as (
 select o.futgal_id from public.futgal_identity_observations o
 group by o.futgal_id having count(distinct o.player_id)>1
)
select p.id, coalesce(o.ids,array[]::text[]),
case when o.ids is null then 'missing'
when cardinality(o.ids)>1 then 'conflicting_ids'
when p.futgal_id is not null and p.futgal_id<>o.ids[1] then 'existing_id_conflict'
when exists(select 1 from public.players other where other.id<>p.id and other.futgal_id=o.ids[1]) then 'existing_owner_conflict'
when exists(select 1 from collisions c where c.futgal_id=o.ids[1]) then 'shared_id_review'
else 'candidate' end
from public.players p left join observations o on o.player_id=p.id
$$;
revoke all on function public.review_futgal_identities() from public,anon,authenticated;
grant execute on function public.review_futgal_identities() to service_role;
commit;
