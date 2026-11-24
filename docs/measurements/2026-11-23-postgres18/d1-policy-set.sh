#!/usr/bin/env bash
# D1, third part: the set spelling inside the policy.
set -euo pipefail
cd "$(dirname "$0")"; . ./lib.sh
INSET="zone_id IN (SELECT unnest(string_to_array(current_setting('app.zones', true), ',')::uuid[]))"
printf 'ALTER POLICY in_scope ON m1.asset_rls USING (%s);\n' "$INSET" > "$STAGE/policy.sql"; chmod a+r "$STAGE/policy.sql"; psqlm "-f $STAGE/policy.sql"
cell() { bench "$1" 1 3 -D n="$2" | sed 's/ tps, / tps /'; }
printf '%-6s %-5s | %-20s\n' query zones "policy, set"
for qn in list type count like; do for n in 1 20 200; do
  printf '%-6s %-5s | %-20s\n' "$qn" "$n" "$(cell "gen/$qn-rls.sql" $n)"
done; done
