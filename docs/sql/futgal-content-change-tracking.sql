-- Apply only after integration validation and approval.
begin;
set local lock_timeout='3s';
alter table public.match_reports add column if not exists content_changed_at timestamptz;
alter table public.standings add column if not exists content_changed_at timestamptz;
create or replace function public.track_futgal_content_change() returns trigger
language plpgsql set search_path='' as $$
declare stamp timestamptz;
begin
 if tg_table_name='match_reports' then stamp:=new.source_extracted_at;
 elsif tg_table_name='standings' then stamp:=new.updated_at;
 else raise exception 'Unexpected tracking table'; end if;
 if tg_op='INSERT' then new.content_changed_at:=stamp;
 elsif (to_jsonb(old)-'source_extracted_at'-'updated_at'-'content_changed_at') is distinct from
       (to_jsonb(new)-'source_extracted_at'-'updated_at'-'content_changed_at') then
   new.content_changed_at:=stamp;
 else new.content_changed_at:=old.content_changed_at;
 end if;
 return new;
end $$;
revoke all on function public.track_futgal_content_change() from public, anon, authenticated;
drop trigger if exists track_futgal_report_change on public.match_reports;
create trigger track_futgal_report_change before insert or update on public.match_reports for each row execute function public.track_futgal_content_change();
drop trigger if exists track_futgal_standings_change on public.standings;
create trigger track_futgal_standings_change before insert or update on public.standings for each row execute function public.track_futgal_content_change();
commit;
