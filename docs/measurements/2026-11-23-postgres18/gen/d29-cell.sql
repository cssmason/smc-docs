BEGIN;
SET LOCAL ROLE m16_module;
SELECT set_config('app.zones', (SELECT list FROM m29.scope WHERE label = '20000' AND zones = 1000), true) IS NOT NULL;
SELECT c.rule_id, c.failed_checks, c.undetermined_checks, c.finding_id FROM m29.result_rule c WHERE c.result_id = (SELECT id FROM m29.result WHERE label = '18000');
COMMIT;
