\set b random(0, 99)
\set fb random(0, 199)
BEGIN;
SET LOCAL ROLE m16_module;
SELECT set_config('app.zones', (SELECT zones FROM m16.scope_set WHERE n = 1000), true);
SELECT c.id, c.severity, c.zone_id, v.is_after_approval FROM m16.exception_coverage v JOIN m16.core_finding c ON c.id = v.finding_id WHERE v.request_id = '01a22c50-365b-7112-a055-5e27aed90fa1' AND v.ended_at IS NULL ORDER BY CASE c.severity WHEN 'critical' THEN 1 WHEN 'high' THEN 2 WHEN 'medium' THEN 3 ELSE 4 END, c.id LIMIT 51;
COMMIT;
