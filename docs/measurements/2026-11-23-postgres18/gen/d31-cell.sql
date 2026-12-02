BEGIN;
SET LOCAL ROLE m16_module;
SELECT set_config('app.zones', (SELECT zones FROM m16.scope_set WHERE n = 1000), true) IS NOT NULL;
SELECT severity_rank, sum(open_count) FROM m31.zone_tracked_count WHERE NOT has_task AND disposition = 'none' AND finding_kind = 'compliance' GROUP BY 1 HAVING sum(open_count) > 0;
COMMIT;
