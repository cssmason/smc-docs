BEGIN;
SET LOCAL ROLE m16_module;
SELECT set_config('app.zones', (SELECT zones FROM m16.scope_set WHERE n = 1000), true);
SELECT zone_id, count(*) FROM m16.finding_detail WHERE resolution = 'not-confirmed' GROUP BY 1 ORDER BY 2 DESC, 1 LIMIT 20;
COMMIT;
