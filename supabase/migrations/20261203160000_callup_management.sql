begin;
create table public.match_callup_locks(match_id text primary key references public.matches(id) on delete cascade,closed boolean not null default true);
alter table public.match_callup_locks enable row level security;
revoke all on public.match_callup_locks from public,anon,authenticated;
grant select,insert,update on public.match_callup_locks to authenticated;
create policy staff_manage on public.match_callup_locks for all to authenticated using(public.is_dorneda_staff()) with check(public.is_dorneda_staff());
create function public.guard_closed_callup() returns trigger language plpgsql security definer set search_path='' as $$
declare mid text;
begin
mid:=case when tg_op='DELETE' then old.match_id else new.match_id end;
perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended(mid,3990553));
if exists(select 1 from public.match_callup_locks where match_id=mid and closed) then raise exception 'Convocatoria cerrada'; end if;
if tg_op='DELETE' then return old; end if; return new;
end $$;
revoke all on function public.guard_closed_callup() from public,anon,authenticated;
create trigger guard_closed_callup before insert or update or delete on public.match_callups for each row execute function public.guard_closed_callup();
create function public.copy_dorneda_callup(p_from text,p_to text) returns integer language plpgsql set search_path='' as $$
declare n integer;
begin
if not public.is_dorneda_staff() then raise exception 'Forbidden' using errcode='42501'; end if;
if p_from=p_to then raise exception 'Same fixture'; end if;
perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended(p_to,3990553));
if exists(select 1 from public.match_callups where match_id=p_to) then raise exception 'La convocatoria de destino debe estar vacía'; end if;
insert into public.match_callups(match_id,player_id,selection) select p_to,player_id,selection from public.match_callups where match_id=p_from;
get diagnostics n=row_count; return n;
end $$;
revoke all on function public.copy_dorneda_callup(text,text) from public,anon,authenticated;
grant execute on function public.copy_dorneda_callup(text,text) to authenticated;
commit;