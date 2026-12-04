-- Operator-only preview, not a public RPC or sender.
-- Bind $1 to a verified upcoming club match ID from trusted server data.
-- Counts are candidates only; per-category consent and endpoint policy still required.
select count(distinct s.id) filter(where r.role='player' and exists(
 select 1 from public.player_account_links l join public.match_callups c on c.player_id=l.player_id
 where l.user_id=r.user_id and c.match_id=$1 and c.selection in ('called','starter','bench')
)) as callup_candidates,
count(distinct s.id) filter(where r.role='player' and exists(
 select 1 from public.player_account_links l where l.user_id=r.user_id
 and not exists(select 1 from public.match_availability a where a.player_id=l.player_id and a.match_id=$1 and a.response in ('available','unavailable'))
)) as attendance_candidates
from public.push_subscriptions s join public.user_roles r on r.user_id=s.user_id;
