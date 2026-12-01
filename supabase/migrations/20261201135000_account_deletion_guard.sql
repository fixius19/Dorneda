begin;
create table public.dorneda_account_deletions(user_id uuid primary key, requested_by uuid not null, requested_at timestamptz not null default now());
alter table public.dorneda_account_deletions enable row level security;
revoke all on public.dorneda_account_deletions from public,anon,authenticated;
create function public.admin_prepare_account_deletion(p_user uuid) returns void language plpgsql security definer set search_path='' as $fn$
begin
 perform pg_catalog.pg_advisory_xact_lock(3990554);
 if not public.is_dorneda_admin() or p_user=auth.uid() then raise exception 'Forbidden' using errcode='42501'; end if;
 if exists(select 1 from public.user_roles where user_id=p_user and role='admin') then raise exception 'Forbidden' using errcode='42501'; end if;
 if not exists(select 1 from public.user_roles where user_id=p_user and role in ('staff','viewer')) and not exists(select 1 from public.dorneda_account_deletions where user_id=p_user) then raise exception 'Account not eligible'; end if;
 insert into public.dorneda_account_deletions(user_id,requested_by) values(p_user,auth.uid()) on conflict do nothing;
 delete from public.user_roles where user_id=p_user;
end $fn$;
create function public.prevent_deleted_account_role() returns trigger language plpgsql security definer set search_path='' as $fn$
begin
 perform pg_catalog.pg_advisory_xact_lock(3990554);
 if exists(select 1 from public.dorneda_account_deletions where user_id=new.user_id) then raise exception 'Account pending deletion' using errcode='42501'; end if;
 return new;
end $fn$;
create trigger guard_deleted_account_role before insert or update on public.user_roles for each row execute function public.prevent_deleted_account_role();
revoke all on function public.admin_prepare_account_deletion(uuid),public.prevent_deleted_account_role() from public,anon,authenticated;
grant execute on function public.admin_prepare_account_deletion(uuid) to authenticated;
commit;
