#!/usr/bin/env bash
# D1, second part: a third spelling of the scope (a set to join with), what another module sees through a view,
# and what FORCE ROW LEVEL SECURITY changes.
set -euo pipefail
cd "$(dirname "$0")"; . ./lib.sh; mkdir -p gen
INSET="zone_id IN (SELECT unnest(string_to_array(current_setting('app.zones', true), ',')::uuid[]))"
ONCE="zone_id = ANY ((SELECT string_to_array(current_setting('app.zones', true), ',')::uuid[])::uuid[])"
mk() { printf "BEGIN;\nSET LOCAL ROLE %s;\nSELECT set_config('app.zones', (SELECT zones FROM m1.scope_set WHERE n = :n), true);\n%s\nCOMMIT;\n" "$2" "$3" > "gen/$1.sql"; }
mk list-cond-set  m1_module "SELECT id, name FROM m1.asset_plain WHERE $INSET ORDER BY name, id LIMIT 50;"
mk type-cond-set  m1_module "SELECT id, name FROM m1.asset_plain WHERE $INSET AND asset_type = 'firewall' ORDER BY name, id LIMIT 50;"
mk count-cond-set m1_module "SELECT count(*) FROM (SELECT 1 FROM m1.asset_plain WHERE $INSET AND asset_type = 'firewall' LIMIT 10001) c;"
mk like-cond-set  m1_module "SELECT id, name FROM m1.asset_plain WHERE $INSET AND name LIKE '%12345%' ORDER BY name, id LIMIT 50;"
mk view-list   m1_other "SELECT id, name FROM m1.pub_asset_rls ORDER BY name, id LIMIT 50;"
mk view-like   m1_other "SELECT id, name FROM m1.pub_asset_rls WHERE name LIKE '%12345%' ORDER BY name, id LIMIT 50;"
mk only-setup  m1_module "SELECT 1;"
cell() { bench "$1" 1 3 -D n="$2" | sed 's/ tps, / tps /'; }
run() { printf '%s\n' "$1" > "$STAGE/run.sql"; chmod a+r "$STAGE/run.sql"; psqlm "-At -f $STAGE/run.sql"; }

echo "== the scope as a set to join with (condition in the query)"
printf '%-6s %-5s | %-20s\n' query zones "query, set"
for qn in list type count like; do for n in 1 20 200; do
  printf '%-6s %-5s | %-20s\n' "$qn" "$n" "$(cell "gen/$qn-cond-set.sql" $n)"
done; done

echo "== the cost of setting the scope itself (BEGIN, SET LOCAL ROLE, set_config, SELECT 1, COMMIT)"
for n in 1 20 200; do printf 'zones %-4s %s\n' "$n" "$(cell gen/only-setup.sql $n)"; done

echo "== a view owned by the owner over the table with the policy (what another module reads)"
run "ALTER POLICY in_scope ON m1.asset_rls USING ($ONCE); ALTER TABLE m1.asset_rls NO FORCE ROW LEVEL SECURITY;"
echo "without FORCE, 20 zones in scope: rows the view returns = $(run "BEGIN; SET LOCAL ROLE m1_other; SELECT set_config('app.zones', (SELECT zones FROM m1.scope_set WHERE n = 20), true) IS NULL; SELECT count(*) FROM m1.pub_asset_rls; COMMIT;" | tail -1) (in scope: $(run "SELECT assets FROM m1.scope_set WHERE n = 20"))"
run "ALTER TABLE m1.asset_rls FORCE ROW LEVEL SECURITY;"
echo "with FORCE, 20 zones in scope:    rows the view returns = $(run "BEGIN; SET LOCAL ROLE m1_other; SELECT set_config('app.zones', (SELECT zones FROM m1.scope_set WHERE n = 20), true) IS NULL; SELECT count(*) FROM m1.pub_asset_rls; COMMIT;" | tail -1)"
echo "with FORCE, no scope set:         rows the view returns = $(run "BEGIN; SET LOCAL ROLE m1_other; SELECT count(*) FROM m1.pub_asset_rls; COMMIT;" | tail -1)"
echo "with FORCE, the owner itself, no scope set (a migration): rows = $(run "BEGIN; SET LOCAL ROLE m1_owner; SELECT count(*) FROM m1.asset_rls; COMMIT;" | tail -1)"
echo "with FORCE, the owner turns it off inside its transaction: rows = $(run "BEGIN; SET LOCAL ROLE m1_owner; ALTER TABLE m1.asset_rls NO FORCE ROW LEVEL SECURITY; SELECT count(*) FROM m1.asset_rls; ALTER TABLE m1.asset_rls FORCE ROW LEVEL SECURITY; COMMIT;" | tail -1)"
printf 'view with FORCE: list  %s (20 zones)  %s (200 zones)\n' "$(cell gen/view-list.sql 20)" "$(cell gen/view-list.sql 200)"
printf 'view with FORCE: like  %s (20 zones)  %s (200 zones)\n' "$(cell gen/view-like.sql 20)" "$(cell gen/view-like.sql 200)"
run "ALTER TABLE m1.asset_rls NO FORCE ROW LEVEL SECURITY;"
