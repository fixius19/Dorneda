begin;
create or replace function public.import_futgal_reports(p_rows jsonb) returns integer language plpgsql security invoker set search_path='' as $$
declare n integer;
begin
perform pg_advisory_xact_lock(3990553);
n := jsonb_array_length(p_rows);
if n is null or n=0 or n>240 or (select count(distinct match_id) from jsonb_populate_recordset(null::public.match_reports,p_rows))<>n then raise exception 'Invalid report count'; end if;
if exists(select 1 from jsonb_populate_recordset(null::public.match_reports,p_rows) r left join public.matches m on m.id=r.match_id where m.id is null or m.competition_id<>'2026-2027-liga' or r.official_report_id is distinct from m.official_report_id or r.source_extracted_at is null or jsonb_typeof(r.payload) is distinct from 'object') then raise exception 'Invalid report linkage'; end if;
if exists(select 1 from public.match_reports s join jsonb_populate_recordset(null::public.match_reports,p_rows) r using(match_id) where s.source_extracted_at>r.source_extracted_at) then raise exception 'Stale reports'; end if;
insert into public.match_reports select * from jsonb_populate_recordset(null::public.match_reports,p_rows) on conflict(match_id) do update set official_report_id=excluded.official_report_id,payload=excluded.payload,source_extracted_at=excluded.source_extracted_at;
return n;
end $$;
revoke all on function public.import_futgal_reports(jsonb) from public,anon,authenticated;
grant execute on function public.import_futgal_reports(jsonb) to service_role;
commit;
