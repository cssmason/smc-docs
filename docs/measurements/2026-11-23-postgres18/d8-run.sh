#!/usr/bin/env bash
# D8 (FEAT-0010): the numbers of a dashboard are counted when they are asked for. Exact counts of the assets in scope,
# in all and by one dimension, on the 2,000,000 assets of D1 (run d1-setup.sql first), under the zone policy.
# One client, 3 s per cell.
set -euo pipefail
cd "$(dirname "$0")"; . ./lib.sh; mkdir -p gen
ONCE="zone_id = ANY ((SELECT string_to_array(current_setting('app.zones', true), ',')::uuid[])::uuid[])"
printf 'SET client_min_messages = warning;\nALTER POLICY in_scope ON m1.asset_rls USING (%s);\nDROP INDEX IF EXISTS m1.asset_rls_zone_type;\nVACUUM (ANALYZE) m1.asset_rls;\n' "$ONCE" > "$STAGE/d8-prep.sql"; chmod a+r "$STAGE/d8-prep.sql"; psqlm "-f $STAGE/d8-prep.sql" >/dev/null
mk() { printf "BEGIN;\nSET LOCAL ROLE m1_module;\nSELECT set_config('app.zones', (SELECT zones FROM m1.scope_set WHERE n = :n), true);\n%s\nCOMMIT;\n" "$2" > "gen/$1.sql"; }
mk d8-total   "SELECT count(*) FROM m1.asset_rls;"
mk d8-by-type "SELECT asset_type, count(*) FROM m1.asset_rls GROUP BY asset_type;"
mk d8-by-zone "SELECT zone_id, count(*) FROM m1.asset_rls GROUP BY zone_id;"
mk d8-one     "SELECT count(*) FROM m1.asset_rls WHERE asset_type = 'firewall';"
mk d8-capped  "SELECT count(*) FROM (SELECT 1 FROM m1.asset_rls WHERE asset_type = 'firewall' LIMIT 10001) c;"
cell() { bench "gen/$1.sql" 1 "${SECS:-3}" -D n="$2" | sed 's/ tps, / tps /'; }
table() {
  printf '%-34s %-22s %-22s %s\n' "" "1 zone (3,533)" "20 zones (70,688)" "200 zones (732,283)"
  printf '%-34s %-22s %-22s %s\n' "every asset in scope"            "$(cell d8-total 1)"   "$(cell d8-total 20)"   "$(cell d8-total 200)"
  printf '%-34s %-22s %-22s %s\n' "by type (6 groups)"              "$(cell d8-by-type 1)" "$(cell d8-by-type 20)" "$(cell d8-by-type 200)"
  printf '%-34s %-22s %-22s %s\n' "by zone"                         "$(cell d8-by-zone 1)" "$(cell d8-by-zone 20)" "$(cell d8-by-zone 200)"
  printf '%-34s %-22s %-22s %s\n' "one type, exact"                 "$(cell d8-one 1)"     "$(cell d8-one 20)"     "$(cell d8-one 200)"
  printf '%-34s %-22s %-22s %s\n' "one type, stops at 10,001"       "$(cell d8-capped 1)"  "$(cell d8-capped 20)"  "$(cell d8-capped 200)"
}
echo "== 1. with the indexes of the list (zone_id, name, id) and (asset_type, name, id)"
table
echo "== 2. with one more index (zone_id, asset_type)"
printf 'SET ROLE m1_owner;\nCREATE INDEX asset_rls_zone_type ON m1.asset_rls (zone_id, asset_type);\nRESET ROLE;\nVACUUM (ANALYZE) m1.asset_rls;\n' > "$STAGE/d8-idx.sql"; chmod a+r "$STAGE/d8-idx.sql"; psqlm "-f $STAGE/d8-idx.sql" >/dev/null
table
echo "the new index: $(psqlm "-At -c \"SELECT pg_size_pretty(pg_relation_size('m1.asset_rls_zone_type'))\"")"
printf 'SET ROLE m1_owner;\nDROP INDEX m1.asset_rls_zone_type;\nRESET ROLE;\n' > "$STAGE/d8-done.sql"; chmod a+r "$STAGE/d8-done.sql"; psqlm "-f $STAGE/d8-done.sql" >/dev/null
