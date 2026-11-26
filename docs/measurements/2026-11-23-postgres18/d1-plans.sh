#!/usr/bin/env bash
# D1, the plans behind two cells of the table: the capped count over 20 zones, the scope written directly and
# written so that it is computed once. Run after d1-run.sh.
set -euo pipefail
cd "$(dirname "$0")"; . ./lib.sh
run() { printf '%s\n' "$1" > "$STAGE/run.sql"; chmod a+r "$STAGE/run.sql"; psqlm "-At -f $STAGE/run.sql"; }
DIRECT="zone_id = ANY (string_to_array(current_setting('app.zones', true), ',')::uuid[])"
ONCE="zone_id = ANY ((SELECT string_to_array(current_setting('app.zones', true), ',')::uuid[])::uuid[])"
for pair in "direct:$DIRECT" "once:$ONCE"; do
  echo "== the capped count, 20 zones, scope written: ${pair%%:*}"
  run "BEGIN; SET LOCAL ROLE m1_module; SELECT set_config('app.zones', (SELECT zones FROM m1.scope_set WHERE n = 20), true) IS NULL;
EXPLAIN (ANALYZE, COSTS OFF, TIMING OFF, BUFFERS OFF) SELECT count(*) FROM (SELECT 1 FROM m1.asset_plain WHERE ${pair#*:} AND asset_type = 'firewall' LIMIT 10001) c; COMMIT;" | grep -v -e '^f$' -e '^t$' -e 'Planning' | sed 's/[0-9a-f]\{8\}-[0-9a-f-]\{27\}/<zone>/g' | cut -c1-200
done
