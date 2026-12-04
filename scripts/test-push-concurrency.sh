#!/usr/bin/env bash
set -euo pipefail
export PGOPTIONS='-c statement_timeout=15000'
psql -v ON_ERROR_STOP=1 <<'SQL'
create role anon;
create role authenticated;
create role service_role bypassrls;
create schema auth;
create table auth.users(id uuid primary key);
create function auth.uid() returns uuid language sql stable as 'select null::uuid';
create table public.user_roles(user_id uuid primary key,role text);
grant select on public.user_roles to service_role;
SQL
for file in push-subscriptions push-consent push-delivery-log push-atomic-claim; do
 psql -v ON_ERROR_STOP=1 -f "sql/$file.sql"
done
psql -v ON_ERROR_STOP=1 <<'SQL'
insert into auth.users values ('00000000-0000-0000-0000-000000000001');
insert into public.user_roles values ('00000000-0000-0000-0000-000000000001','player');
insert into public.push_consents values ('00000000-0000-0000-0000-000000000001','attendance'),('00000000-0000-0000-0000-000000000001','fixture');
insert into public.push_subscriptions(id,user_id,endpoint,p256dh,auth)
select ('00000000-0000-0000-0000-00000000000'||i)::uuid,'00000000-0000-0000-0000-000000000001','https://fcm.googleapis.com/test'||i,repeat('A',87),repeat('B',22) from generate_series(2,3) i;
SQL
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
claim(){ psql -X -qAt -v ON_ERROR_STOP=1 -c "set role service_role; select public.claim_push_attempt('00000000-0000-0000-0000-00000000000$1',repeat('$2',64),'$3',$4);"; }
claim 2 a attendance "'m1'" >"$tmp/a" & a=$!
claim 3 b attendance "'m1'" >"$tmp/b" & b=$!
wait "$a"; wait "$b"
test "$(cat "$tmp/a" "$tmp/b" | sort | tr '\n' ' ')" = 'f t '
psql -v ON_ERROR_STOP=1 -c 'truncate public.push_delivery_log'
pids=()
for i in 1 2 3 4 5 6 7 8; do claim 2 "$i" fixture NULL >"$tmp/$i" & pids+=("$!"); done
for p in "${pids[@]}"; do wait "$p"; done
test "$(grep -hxc t "$tmp"/[1-8] | awk '{s+=$1} END{print s}')" = 5
echo 'Concurrent attendance and daily limit checks passed'

psql -v ON_ERROR_STOP=1 <<'SQL'
create table public.matches(id text primary key,home_team_id text,away_team_id text,kickoff timestamptz,home_score int,away_score int,status text);
create table public.player_account_links(user_id uuid,player_id uuid);
create table public.match_availability(match_id text,player_id uuid,response text);
grant select on public.matches,public.player_account_links,public.match_availability to service_role;
insert into public.matches values
('valid','3990553','other',now()+interval '24 hours',null,null,'PROGRAMADO'),
('far','3990553','other',now()+interval '72 hours',null,null,'PROGRAMADO'),
('suspended','3990553','other',now()+interval '24 hours',null,null,'SUSPENDIDO'),
('foreign','other','another',now()+interval '24 hours',null,null,'PROGRAMADO'),
('played','3990553','other',now()+interval '24 hours',1,0,'PROGRAMADO');
insert into public.player_account_links values ('00000000-0000-0000-0000-000000000001','00000000-0000-0000-0000-000000000004');
SQL
psql -v ON_ERROR_STOP=1 -f sql/push-attendance-candidates.sql
psql -v ON_ERROR_STOP=1 <<'SQL'
do $$ begin
if (select count(*) from public.push_attendance_candidates('valid'))<>2 then raise exception 'Eligible devices missing'; end if;
if exists(select 1 from unnest(array['far','suspended','foreign','played','unknown']) m cross join lateral public.push_attendance_candidates(m)) then raise exception 'Ineligible match'; end if;
insert into public.match_availability values ('valid','00000000-0000-0000-0000-000000000004','available');
if exists(select 1 from public.push_attendance_candidates('valid')) then raise exception 'Already available'; end if;
update public.match_availability set response='unavailable';
if exists(select 1 from public.push_attendance_candidates('valid')) then raise exception 'Already unavailable'; end if;
update public.match_availability set response='pending';
if (select count(*) from public.push_attendance_candidates('valid'))<>2 then raise exception 'Pending missing'; end if;
delete from public.push_consents where category='attendance';
if exists(select 1 from public.push_attendance_candidates('valid')) then raise exception 'Missing consent'; end if;
end $$;
SQL
echo 'Attendance filters passed'

psql -v ON_ERROR_STOP=1 -f sql/push-attendance-claim.sql
psql -v ON_ERROR_STOP=1 <<'SQL'
truncate public.push_delivery_log;
insert into public.push_consents values ('00000000-0000-0000-0000-000000000001','attendance');
do $$ declare s uuid:='00000000-0000-0000-0000-000000000002'; begin
update public.match_availability set response='available';
if public.claim_attendance_push(s,repeat('a',64),'valid') then raise exception 'Stale response'; end if;
update public.match_availability set response='pending';
update public.user_roles set role='viewer';
if public.claim_attendance_push(s,repeat('a',64),'valid') then raise exception 'Stale role'; end if;
update public.user_roles set role='player';
delete from public.player_account_links;
if public.claim_attendance_push(s,repeat('a',64),'valid') then raise exception 'Stale link'; end if;
insert into public.player_account_links values ('00000000-0000-0000-0000-000000000001','00000000-0000-0000-0000-000000000004');
if not public.claim_attendance_push(s,repeat('a',64),'valid') then raise exception 'Valid claim denied'; end if;
end $$;
SQL
