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
