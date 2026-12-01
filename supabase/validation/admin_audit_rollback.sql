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
do $validation$
declare a uuid; p uuid; n uuid; f uuid;
begin
 select user_id into strict a from public.user_roles where role='admin' limit 1;
 select player_id into strict p from public.squads where team_id='3990553' and season_id='2026-2027' limit 1;
 if has_table_privilege('anon','public.admin_audit_log','SELECT') or has_table_privilege('authenticated','public.admin_audit_log','INSERT') or has_table_privilege('authenticated','public.admin_audit_log','UPDATE') or has_table_privilege('authenticated','public.admin_audit_log','DELETE') then raise exception 'Unexpected audit grants'; end if;
 execute 'set local role authenticated';
 perform set_config('request.jwt.claim.sub',a::text,true);
 perform set_config('request.jwt.claims',json_build_object('sub',a,'role','authenticated')::text,true);
 n:=public.admin_add_note(p,'ROLLBACK TEST');
 f:=public.admin_add_fee(p,1,null,'ROLLBACK TEST');
 perform public.admin_edit_note(n,'ROLLBACK EDIT');
 perform public.admin_edit_fee(f,2,null,'ROLLBACK EDIT');
 perform public.admin_delete_note(n);
 perform public.admin_delete_fee(f);
 if (select count(*) from public.admin_audit_log where actor_id=a and record_id in(n,f))<>6 then raise exception 'Audit count mismatch'; end if;
 if (select count(distinct (entity,operation)) from public.admin_audit_log where actor_id=a and record_id in(n,f))<>6 then raise exception 'Audit operation mismatch'; end if;
 perform set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000001',true);
 perform set_config('request.jwt.claims','{"sub":"00000000-0000-4000-8000-000000000001","role":"authenticated"}',true);
 if exists(select 1 from public.admin_audit_log) then raise exception 'Unauthorized audit visibility'; end if;
 execute 'reset role';
end $validation$;
select 'Audit checks passed' as validation,true as passed;
rollback;
