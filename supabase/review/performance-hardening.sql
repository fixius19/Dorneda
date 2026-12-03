-- Performance hardening: apply in a transaction after review.
create index if not exists fee_targets_player_idx on public.fee_targets(player_id);
create index if not exists match_availability_player_idx on public.match_availability(player_id);
create index if not exists match_callups_player_idx on public.match_callups(player_id);
create index if not exists scouting_artifacts_season_idx on public.scouting_artifacts(season_id);
create index if not exists scouting_notes_season_idx on public.scouting_notes(season_id);
-- Only remove redundant policies when unconditional public SELECT remains.
do $$
declare t text;
begin
foreach t in array array['competitions','matches','seasons','standings','teams'] loop
 if not exists(select 1 from pg_policies where schemaname='public' and tablename=t and policyname='public_sports_read' and cmd='SELECT' and permissive='PERMISSIVE' and qual='true' and roles @> array['anon','authenticated']::name[]) then
 raise exception 'Unexpected public read policy on %',t;
 end if;
 execute format('drop policy if exists optimized_read on public.%I',t);
end loop;
end $$;
