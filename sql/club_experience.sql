begin;
create table public.club_publications (
 id uuid primary key default gen_random_uuid(),
 kind text not null check(kind in ('news','gallery')),
 title text not null check(length(trim(title)) between 1 and 150),
 body text not null default '' check(length(body)<=8000),
 image_url text check(length(image_url)<=2048 and image_url like 'https://%'),
 published boolean not null default false,
 created_at timestamptz not null default now(),
 check(kind <> 'gallery' or image_url is not null)
);
alter table public.club_publications enable row level security;
grant select on public.club_publications to anon,authenticated;
grant insert,update,delete on public.club_publications to authenticated;
create policy publications_read on public.club_publications for select to anon,authenticated using(published);
create policy publications_admin on public.club_publications for all to authenticated using((select public.is_dorneda_admin())) with check((select public.is_dorneda_admin()));
create table public.club_mvp_confirmations (
 match_id text references public.matches(id) on delete cascade,
 player_id uuid references public.players(id) on delete cascade,
 primary key(match_id,player_id)
);
alter table public.club_mvp_confirmations enable row level security;
grant select,insert,delete on public.club_mvp_confirmations to authenticated;
create policy confirmations_read on public.club_mvp_confirmations for select to authenticated using((select public.is_dorneda_member()));
create policy confirmations_insert on public.club_mvp_confirmations for insert to authenticated with check(
 (select public.is_dorneda_staff()) and exists(select 1 from public.match_lineups l join public.matches m on m.id=l.match_id where l.match_id=club_mvp_confirmations.match_id and l.player_id=club_mvp_confirmations.player_id and l.team_id='3990553' and m.home_score is not null and m.away_score is not null));
create policy confirmations_delete on public.club_mvp_confirmations for delete to authenticated using((select public.is_dorneda_staff()));
create table public.club_mvp_windows (
 match_id text primary key references public.matches(id) on delete cascade,
 opened_at timestamptz not null default now(),
 closes_at timestamptz not null default (now()+interval '72 hours'),
 check(closes_at=opened_at+interval '72 hours')
);
alter table public.club_mvp_windows enable row level security;
grant select on public.club_mvp_windows to authenticated;
grant insert(match_id) on public.club_mvp_windows to authenticated;
create policy windows_read on public.club_mvp_windows for select to authenticated using((select public.is_dorneda_member()));
create policy windows_open on public.club_mvp_windows for insert to authenticated with check(
 (select public.is_dorneda_staff()) and exists(select 1 from public.matches m where m.id=club_mvp_windows.match_id and '3990553' in (m.home_team_id,m.away_team_id) and m.home_score is not null and m.away_score is not null)
);
create function public.club_mvp_guard_confirmation()
returns trigger language plpgsql security invoker set search_path='' as $
declare mid text;
begin
 if TG_OP='DELETE' then mid:=old.match_id; else mid:=new.match_id; end if;
 perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended(mid,0));
 if exists(select 1 from public.club_mvp_windows w where w.match_id=mid) then
  raise exception 'La votación ya está abierta';
 end if;
 if TG_OP='DELETE' then return old; end if;
 return new;
end;
$;
create trigger club_mvp_guard_confirmation before insert or delete on public.club_mvp_confirmations
for each row execute function public.club_mvp_guard_confirmation();
create function public.club_mvp_lock_opening()
returns trigger language plpgsql security invoker set search_path='' as $
begin
 perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended(new.match_id,0));
 return new;
end;
$;
create trigger club_mvp_lock_opening before insert on public.club_mvp_windows
for each row execute function public.club_mvp_lock_opening();
create table public.club_mvp_votes (
 match_id text references public.matches(id) on delete cascade,
 user_id uuid references auth.users(id) on delete cascade,
 player_id uuid not null references public.players(id) on delete cascade,
 created_at timestamptz not null default now(),
 primary key(match_id,user_id)
);
alter table public.club_mvp_votes enable row level security;
grant select,insert on public.club_mvp_votes to authenticated;
create policy votes_own on public.club_mvp_votes for select to authenticated using(user_id=(select auth.uid()));
create policy votes_insert on public.club_mvp_votes for insert to authenticated with check(
 user_id=(select auth.uid()) and exists(select 1 from public.club_mvp_windows w where w.match_id=club_mvp_votes.match_id and now()>=w.opened_at and now()<w.closes_at) and exists(select 1 from public.user_roles r where r.user_id=(select auth.uid()) and r.role in ('player','staff','admin'))
 and exists(select 1 from public.match_lineups l join public.matches m on m.id=l.match_id where l.match_id=club_mvp_votes.match_id and l.player_id=club_mvp_votes.player_id and l.team_id='3990553' and m.home_score is not null and m.away_score is not null and (l.starter or l.minutes>0 or exists(select 1 from public.match_events e where e.match_id=l.match_id and e.player_id=l.player_id and e.team_id=l.team_id and e.event_type in ('goal','penalty_goal','own_goal')) or exists(select 1 from public.club_mvp_confirmations c where c.match_id=l.match_id and c.player_id=l.player_id)))
);
create function public.club_mvp_results(p_match_id text)
returns table(player_id uuid, votes bigint)
language sql stable security definer set search_path=''
as $
 select v.player_id,count(*) from public.club_mvp_votes v
 where v.match_id=p_match_id and auth.uid() is not null
 and exists(select 1 from public.user_roles r where r.user_id=auth.uid() and r.role in ('player','staff','admin'))
 group by v.player_id order by count(*) desc,v.player_id
$;
revoke all on function public.club_mvp_results(text) from public,anon,authenticated;
grant execute on function public.club_mvp_results(text) to authenticated;
commit;
