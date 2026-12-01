begin;
create table public.admin_audit_log (
 id bigint generated always as identity primary key,
 occurred_at timestamptz not null default clock_timestamp(),
 actor_id uuid,
 entity text not null,
 record_id uuid not null,
 operation text not null check(operation in ('INSERT','UPDATE','DELETE'))
);
alter table public.admin_audit_log enable row level security;
revoke all on public.admin_audit_log from public,anon,authenticated;
grant select on public.admin_audit_log to authenticated;
create policy admin_audit_read on public.admin_audit_log for select to authenticated using(public.is_dorneda_admin());
create function public.capture_admin_audit() returns trigger language plpgsql security definer set search_path='' as $audit$
declare row_data jsonb;
begin
 if tg_op='DELETE' then row_data:=to_jsonb(old); else row_data:=to_jsonb(new); end if;
 insert into public.admin_audit_log(actor_id,entity,record_id,operation)
 values(auth.uid(),tg_table_name,coalesce(row_data->>'id',row_data->>'user_id')::uuid,tg_op);
 return null;
end $audit$;
revoke all on function public.capture_admin_audit() from public,anon,authenticated;
create trigger audit_fees after insert or update or delete on public.player_fees for each row execute function public.capture_admin_audit();
create trigger audit_notes after insert or update or delete on public.player_notes for each row execute function public.capture_admin_audit();
create trigger audit_roles after insert or update or delete on public.user_roles for each row execute function public.capture_admin_audit();
commit;
