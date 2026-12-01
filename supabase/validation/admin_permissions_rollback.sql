begin;
select c.relname as tabla,c.relrowsecurity as rls,
 has_table_privilege('anon',c.oid,'SELECT') as anon_lectura,
 has_table_privilege('authenticated',c.oid,'INSERT') as usuario_insert,
 has_table_privilege('authenticated',c.oid,'UPDATE') as usuario_update,
 has_table_privilege('authenticated',c.oid,'DELETE') as usuario_delete
from pg_class c join pg_namespace n on n.oid=c.relnamespace
where n.nspname='public' and c.relname in ('profiles','user_roles','player_notes','player_fees')
order by c.relname;
select tablename,policyname,roles,cmd,qual,with_check from pg_policies
where schemaname='public' and tablename in ('profiles','user_roles','player_notes','player_fees')
order by tablename,policyname;
select has_function_privilege('anon','public.is_dorneda_admin()','EXECUTE') as anon_admin_rpc,
has_function_privilege('authenticated','public.is_dorneda_admin()','EXECUTE') as authenticated_admin_rpc;
-- Synthetic identity: no real account is created or modified.
set local role authenticated;
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000001',true);
select set_config('request.jwt.claims','{"sub":"00000000-0000-4000-8000-000000000001","role":"authenticated"}',true);
select public.is_dorneda_admin() as synthetic_admin,
(select count(*) from public.player_notes) as visible_notes,
(select count(*) from public.player_fees) as visible_fees,
(select count(*) from public.user_roles) as visible_roles;
rollback;
