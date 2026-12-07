begin;
create schema if not exists dorneda_private;
revoke all on schema dorneda_private from public,anon,authenticated;
create function dorneda_private.queue_callup_publication()
returns trigger language plpgsql security definer set search_path='' as $$
begin
 if new.closed is not true then return new; end if;
 if TG_OP='UPDATE' then
  if old.closed is true then return new; end if;
 end if;
 if not exists(select 1 from public.user_roles where user_id=auth.uid() and role in ('staff','admin')) then
  raise exception 'Unauthorized callup publication';
 end if;
 insert into public.push_match_events(match_id,category,revision,expires_at)
 select distinct m.id,'callup',c.player_id::text,least(m.kickoff,now()+interval '48 hours')
 from public.matches m join public.match_callups c on c.match_id=m.id
 where m.id=new.match_id and '3990553' in (m.home_team_id,m.away_team_id)
 and m.kickoff>now() and lower(m.status) in ('scheduled','programado')
 and c.selection in ('called','starter','bench')
 on conflict(match_id,category,revision) do nothing;
 return new;
end $$;
revoke all on function dorneda_private.queue_callup_publication() from public,anon,authenticated;
-- Reserve deduplication keys for already published future callups without delivery.
lock table public.match_callup_locks in share row exclusive mode;
insert into public.push_match_events(match_id,category,revision,created_at,expires_at)
select distinct m.id,'callup',c.player_id::text,now()-interval '2 seconds',now()-interval '1 second'
from public.match_callup_locks l
join public.matches m on m.id=l.match_id
join public.match_callups c on c.match_id=m.id
where l.closed and m.kickoff>now() and '3990553' in (m.home_team_id,m.away_team_id)
and c.selection in ('called','starter','bench')
on conflict(match_id,category,revision) do nothing;
create trigger push_callup_publication after insert or update of closed on public.match_callup_locks
for each row execute function dorneda_private.queue_callup_publication();
commit;
