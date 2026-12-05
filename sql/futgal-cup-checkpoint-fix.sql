-- Apply after restoring the base futgal_checkpoints table.
-- Production fix verified 2026-12-05; preserves existing rows and grants.
BEGIN;
ALTER TABLE public.futgal_checkpoints
  DROP CONSTRAINT futgal_checkpoints_id_check,
  ADD CONSTRAINT futgal_checkpoints_id_check
    CHECK (id IN ('2026-2027-liga', '2026-2027-copa1'));
COMMIT;
