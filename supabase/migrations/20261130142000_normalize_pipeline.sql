begin;
create function public.normalize_futgal_pipeline() returns jsonb
language plpgsql security invoker set search_path='' as $$
declare lineups jsonb; events jsonb; observations bigint; linked bigint;
begin
perform pg_advisory_xact_lock(3990553);
lineups := public.reconcile_futgal_lineups();
observations := public.collect_futgal_identity_observations();
linked := public.link_futgal_identity_candidates();
events := public.reconcile_futgal_events();
return jsonb_build_object('lineups',lineups,'events',events,'new_observations',observations,'linked_players',linked);
end $$;
revoke all on function public.normalize_futgal_pipeline() from public,anon,authenticated;
grant execute on function public.normalize_futgal_pipeline() to service_role;
commit;
