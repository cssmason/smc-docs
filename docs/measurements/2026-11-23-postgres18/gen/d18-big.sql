\set b random(0, 99)
BEGIN;
SET LOCAL ROLE m16_module;
SELECT set_config('app.zones', (SELECT zones FROM m16.scope_set WHERE n = 1000), true);
SELECT c.id, c.kind, c.severity, c.reported_severity, s.score FROM m16.core_finding c JOIN m16.weakness_score s ON s.weakness_id = c.subject_id WHERE c.state = 'open' AND c.asset_id = '01a22a61-670e-7ae7-879c-107e481d56cb' ORDER BY s.score DESC, c.id;
COMMIT;
