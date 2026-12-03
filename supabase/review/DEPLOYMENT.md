# Hardening deployment checklist

Do not publish historical backup contents or remove existing backups until an independently verified private copy exists.

1. Verify current database backup and restore procedure.
2. Run performance-hardening.sql and futgal-dispatch-guard.sql in a transaction with rollback first.
3. Apply reviewed SQL using tracked migrations. Verify five indexes, five retained public SELECT policies, and service-only reservation RPC.
4. Deploy futgal-sync only after the reservation RPC exists. Preserve explicit getUser and admin checks. Test status and unauthorized rejection; coordinate a single manual dispatch and verify duplicate rejection.
5. Confirm all PR checks pass, merge approved PR, publish web workflow from dorneda-v2.
6. Verify guest sports views, authenticated roles, attendance, Excel exports, announcements and synchronization.

Rollback: restore previous Edge function before removing reservation RPC/table; restore previous web deployment if needed. Keep performance indexes unless a measured regression requires removal. Restore removed policies from their original definitions if required. Never drop backup data as part of this deployment.

Historical backup containment and leaked-password protection remain separate outstanding security items. CI backup guard must be a required check to enforce merges.
