-- Install after push-attendance-candidates and push-atomic-claim.
begin;
create function public.claim_attendance_push(p_subscription uuid,p_event text,p_match text)
returns boolean language plpgsql security invoker set search_path='' as $$
begin
 if not exists(select 1 from public.push_attendance_candidates(p_match) c where c.id=p_subscription) then return false; end if;
 return public.claim_push_attempt(p_subscription,p_event,'attendance',p_match);
end $$;
revoke all on function public.claim_attendance_push(uuid,text,text) from public,anon,authenticated;
grant execute on function public.claim_attendance_push(uuid,text,text) to service_role;
commit;
