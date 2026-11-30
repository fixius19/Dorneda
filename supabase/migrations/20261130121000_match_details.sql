begin;
alter table public.matches add column venue text, add column referee text, add column report_url text, add column source_date text, add column source_time text;
commit;
