begin;
create function public.persist_push_match_events(p_match text,p_previous jsonb,p_next jsonb,p_events jsonb)
returns boolean language plpgsql security invoker set search_path='' as $$
declare old_snapshot jsonb; e jsonb;
begin
 if p_match is null or pg_catalog.jsonb_typeof(p_next) is distinct from 'object' or pg_catalog.jsonb_typeof(p_events) is distinct from 'array' then raise exception 'Invalid event batch'; end if;
 if pg_catalog.jsonb_array_length(p_events)>210 then raise exception 'Event batch too large'; end if;
 perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended('dorneda-match-event:'||p_match,0));
 if not exists(select 1 from public.matches m where m.id=p_match and '3990553' in (m.home_team_id,m.away_team_id)) then raise exception 'Invalid club match'; end if;
 select snapshot into old_snapshot from public.push_match_snapshots where match_id=p_match;
 if old_snapshot is distinct from p_previous then return false; end if;
 if old_snapshot is null and pg_catalog.jsonb_array_length(p_events)>0 then raise exception 'Baseline must be silent'; end if;
 for e in select value from pg_catalog.jsonb_array_elements(p_events) loop
  insert into public.push_match_events(match_id,category,revision,expires_at)
  values(p_match,e->>'category',e->>'revision',(e->>'expires_at')::timestamptz)
  on conflict(match_id,category,revision) do nothing;
 end loop;
 insert into public.push_match_snapshots(match_id,snapshot,updated_at)
 values(p_match,p_next,pg_catalog.clock_timestamp())
 on conflict(match_id) do update set snapshot=excluded.snapshot,updated_at=excluded.updated_at;
 return true;
end $$;
revoke all on function public.persist_push_match_events(text,jsonb,jsonb,jsonb) from public,anon,authenticated;
grant execute on function public.persist_push_match_events(text,jsonb,jsonb,jsonb) to service_role;
commit;
