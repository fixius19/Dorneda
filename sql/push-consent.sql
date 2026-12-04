-- Manual installation only. Absence of a row means no consent.
begin;
create table public.push_consents (
 user_id uuid not null references auth.users(id) on delete cascade,
 category text not null check(category in ('fixture','upcoming','callup','attendance','staff','sync')),
 primary key(user_id,category)
);
alter table public.push_consents enable row level security;
revoke all on public.push_consents from public,anon,authenticated;
grant select,insert,delete on public.push_consents to authenticated;
grant select on public.push_consents to service_role;
create policy consent_own_read on public.push_consents for select to authenticated using ((select auth.uid())=user_id);
create policy consent_own_delete on public.push_consents for delete to authenticated using ((select auth.uid())=user_id);
create policy consent_own_insert on public.push_consents for insert to authenticated with check (
 (select auth.uid())=user_id and exists (
 select 1 from public.user_roles r where r.user_id=(select auth.uid()) and (
 (category in ('fixture','upcoming') and r.role in ('player','staff','admin','club_friend','viewer'))
 or (category in ('callup','attendance') and r.role='player')
 or (category='staff' and r.role in ('staff','admin'))
 or (category='sync' and r.role='admin')
 )));
commit;
-- Sender must join current consent and current role on every attempt.
