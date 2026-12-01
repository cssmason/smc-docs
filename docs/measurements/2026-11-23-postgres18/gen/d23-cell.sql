BEGIN;
SET LOCAL ROLE m16_module;
SELECT set_config('app.zones', (SELECT zones FROM m16.scope_set WHERE n = 1000), true);
SELECT count(*) FILTER (WHERE NOT stale) AS found, count(*) FILTER (WHERE stale) AS skipped FROM (SELECT EXISTS (SELECT 1 FROM m16.finding_link l JOIN m16.scan_source x ON x.id = l.source_id WHERE l.finding_id = d.id AND l.is_reporting AND x.is_stale) AS stale FROM m16.finding_detail d WHERE state = 'open' AND last_seen_at < now() - interval '90 days') t;
COMMIT;
