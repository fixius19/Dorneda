begin;
set local lock_timeout='3s';
alter table public.futgal_checkpoints drop constraint futgal_checkpoints_id_check, add constraint futgal_checkpoints_id_check check (id in ('2026-2027-liga','2026-2027-copa1','2026-2027-liga-recovery'));
commit;
