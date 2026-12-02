BEGIN;
SET LOCAL ROLE m16_module;
SELECT set_config('app.zones', (SELECT zones FROM m16.scope_set WHERE n = 1000), true);
SET LOCAL enable_bitmapscan = off;
SET LOCAL enable_sort = off;
SET LOCAL max_parallel_workers_per_gather = 0;
SELECT f.id, f.asset_id, f.zone_id, f.weakness_id, f.port, f.protocol, f.component, f.path, f.state, f.severity_rank, f.severity_source, f.is_authenticated, f.source_count, f.first_seen_at, f.opened_at, f.last_seen_at FROM (SELECT k.id FROM unnest('{1,2}'::smallint[]) c(r) CROSS JOIN generate_series(1, 4) s(v) CROSS JOIN LATERAL (SELECT k.first_seen_at, k.id FROM m16.finding_crit k WHERE k.state = 'open' AND k.asset_criticality_rank = c.r AND k.severity_rank = s.v ORDER BY k.first_seen_at DESC, k.id DESC LIMIT 51) k ORDER BY k.first_seen_at DESC, k.id DESC LIMIT 51) top JOIN m16.finding_detail f ON f.id = top.id ORDER BY f.first_seen_at DESC, f.id DESC;
COMMIT;
