BEGIN;
SET LOCAL ROLE m16_module;
SELECT set_config('app.zones', (SELECT zones FROM m16.scope_set WHERE n = 1000), true);
SET LOCAL enable_bitmapscan = off;
SET LOCAL enable_sort = off;
SET LOCAL enable_seqscan = off;
SELECT id FROM m16.finding_detail WHERE  state = 'open' AND disposition = 'none' ORDER BY severity_rank, first_seen_at, id LIMIT 51;
COMMIT;
