begin;
-- Only public sporting catalogue, results and standings. No player or private tables.
do $$ declare t text; begin
foreach t in array array['seasons','teams','competitions','matches','standings'] loop
execute format('grant select on public.%I to anon',t);
execute format('create policy public_sports_read on public.%I for select to anon,authenticated using (true)',t);
end loop;
end $$;
commit;
