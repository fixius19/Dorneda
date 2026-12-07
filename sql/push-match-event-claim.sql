begin;
create function public.claim_match_event_push(p_event bigint,p_subscription uuid)
returns boolean language plpgsql security invoker set search_path='' as $$
declare e record; event_key text;
begin
 select id,match_id,category into e from public.push_match_events where id=p_event and expires_at>pg_catalog.clock_timestamp();
 if not found then return false; end if;
 if not exists(select 1 from public.push_match_event_candidates(p_event) c where c.subscription_id=p_subscription) then return false; end if;
 event_key:=pg_catalog.encode(pg_catalog.sha256(pg_catalog.convert_to('dorneda-match-event:'||e.id::text,'UTF8')),'hex');
 return public.claim_push_attempt(p_subscription,event_key,e.category,e.match_id);
end $$;
revoke all on function public.claim_match_event_push(bigint,uuid) from public,anon,authenticated;
grant execute on function public.claim_match_event_push(bigint,uuid) to service_role;
commit;
