#!/usr/bin/env bash
# D1 (ZONE-Q04): four list queries, with the zone scope written in the query and with a row policy,
# each with two spellings of the scope expression. One client, 3 s per cell, tables vacuumed first.
set -euo pipefail
cd "$(dirname "$0")"; . ./lib.sh; mkdir -p gen
[ "${SKIP_SETUP:-0}" = 1 ] || psqlf d1-setup.sql >/dev/null 2>&1
DIRECT="zone_id = ANY (string_to_array(current_setting('app.zones', true), ',')::uuid[])"
ONCE="zone_id = ANY ((SELECT string_to_array(current_setting('app.zones', true), ',')::uuid[])::uuid[])"
mk() { # mk <file> <role> <sql>
  printf "BEGIN;\nSET LOCAL ROLE %s;\nSELECT set_config('app.zones', (SELECT zones FROM m1.scope_set WHERE n = :n), true);\n%s\nCOMMIT;\n" "$2" "$3" > "gen/$1.sql"
}
for v in direct once; do
  if [[ $v == direct ]]; then S=$DIRECT; else S=$ONCE; fi
  mk "list-cond-$v"  m1_module "SELECT id, name FROM m1.asset_plain WHERE $S ORDER BY name, id LIMIT 50;"
  mk "type-cond-$v"  m1_module "SELECT id, name FROM m1.asset_plain WHERE $S AND asset_type = 'firewall' ORDER BY name, id LIMIT 50;"
  mk "count-cond-$v" m1_module "SELECT count(*) FROM (SELECT 1 FROM m1.asset_plain WHERE $S AND asset_type = 'firewall' LIMIT 10001) c;"
  mk "like-cond-$v"  m1_module "SELECT id, name FROM m1.asset_plain WHERE $S AND name LIKE '%12345%' ORDER BY name, id LIMIT 50;"
done
mk list-rls  m1_module "SELECT id, name FROM m1.asset_rls ORDER BY name, id LIMIT 50;"
mk type-rls  m1_module "SELECT id, name FROM m1.asset_rls WHERE asset_type = 'firewall' ORDER BY name, id LIMIT 50;"
mk count-rls m1_module "SELECT count(*) FROM (SELECT 1 FROM m1.asset_rls WHERE asset_type = 'firewall' LIMIT 10001) c;"
mk like-rls  m1_module "SELECT id, name FROM m1.asset_rls WHERE name LIKE '%12345%' ORDER BY name, id LIMIT 50;"

psqlm "-c 'VACUUM (ANALYZE) m1.asset_plain' -c 'VACUUM (ANALYZE) m1.asset_rls'"
policy() { printf 'ALTER POLICY in_scope ON m1.asset_rls USING (%s);\n' "$1" > "$STAGE/policy.sql"; chmod a+r "$STAGE/policy.sql"; psqlm "-f $STAGE/policy.sql"; }
cell() { bench "$1" 1 "${SECS:-3}" -D n="$2" | sed 's/ tps, / tps /'; }

printf '%-6s %-5s | %-20s %-20s | %-20s %-20s\n' query zones "query, direct" "query, once" "policy, direct" "policy, once"
for qn in list type count like; do
  for n in 1 20 200; do
    a=$(cell "gen/$qn-cond-direct.sql" $n); b=$(cell "gen/$qn-cond-once.sql" $n)
    policy "$DIRECT"; c=$(cell "gen/$qn-rls.sql" $n)
    policy "$ONCE";   d=$(cell "gen/$qn-rls.sql" $n)
    printf '%-6s %-5s | %-20s %-20s | %-20s %-20s\n' "$qn" "$n" "$a" "$b" "$c" "$d"
  done
done
