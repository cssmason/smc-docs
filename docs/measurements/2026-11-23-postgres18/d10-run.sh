#!/usr/bin/env bash
# D10 (FEAT-0011): who reads which zone rules, who may write them, and what the database itself refuses about a
# change. Checks first, then how long the two reads of the specification take.
# One client, 3 s per cell.
set -euo pipefail
cd "$(dirname "$0")"; . ./lib.sh; mkdir -p gen
[ "${SKIP_SETUP:-0}" = 1 ] || psqlf d10-setup.sql >/dev/null 2>&1
# run a snippet; print the error if there is one, the last line of output otherwise
run() {
  printf 'SET client_min_messages = warning;\n%s\n' "$1" > "$STAGE/run.sql"; chmod a+r "$STAGE/run.sql"
  local out; out=$({ psqlm "-At -f $STAGE/run.sql" 2>&1 || true; } | grep -v -e '^BEGIN$' -e '^SET$' -e '^ROLLBACK$' -e '^COMMIT$' -e '^$')
  if grep -q 'ERROR:' <<<"$out"; then grep -m1 'ERROR:' <<<"$out" | sed -e 's/^.*ERROR: */refused: /'; else tail -1 <<<"$out"; fi
}
AS="BEGIN; SET LOCAL ROLE m8_module; SELECT set_config('app.zones', zones, true) IS NOT NULL FROM m8.caller WHERE name ="
ZID() { psqlm "-At -c \"SELECT id FROM m8.zone WHERE n = $1\""; }
CALLERS="leaf branch top all nobody"

echo "== 0. rules a caller reads: through the table (policy) / through the function / expected (in scope + above), of 12,000"
for c in $CALLERS; do
  want=$(run "WITH RECURSIVE s AS (SELECT unnest(string_to_array(nullif(zones, ''), ',')::uuid[]) AS id FROM m8.caller WHERE name = '$c'),
    up AS (SELECT z.id, z.parent_id FROM m8.zone z JOIN s ON s.id = z.id UNION SELECT p.id, p.parent_id FROM m8.zone p JOIN up ON up.parent_id = p.id)
    SELECT (SELECT count(*) FROM m8.zone_rule WHERE zone_id IN (SELECT id FROM s)) || ' + ' ||
           (SELECT count(*) FROM m8.zone_rule WHERE zone_id IN (SELECT id FROM up) AND zone_id NOT IN (SELECT id FROM s));")
  got=$(run "$AS '$c'; SELECT (SELECT count(*) FROM m8.zone_rule) || ' / ' || (SELECT count(*) FROM m8.zone_rule_in_sight()); ROLLBACK;")
  echo "$c: $got / $want"
done

echo "== 1. what must not be read"
echo "leaf, a rule of the zone next to it, through the function: $(run "$AS 'leaf'; SELECT count(*) FROM m8.zone_rule_in_sight(NULL, ARRAY['$(ZID 41)']::uuid[]); ROLLBACK;") rows"
echo "leaf, the rules of the zone above it, through the function: $(run "$AS 'leaf'; SELECT count(*) FROM m8.zone_rule_in_sight(NULL, ARRAY['$(ZID 4)']::uuid[]); ROLLBACK;") rows (the table: $(run "$AS 'leaf'; SELECT count(*) FROM m8.zone_rule WHERE zone_id = '$(ZID 4)'; ROLLBACK;"))"
echo "branch, the rules of another branch under the same top: $(run "$AS 'branch'; SELECT count(*) FROM m8.zone_rule_in_sight(NULL, ARRAY['$(ZID 5)', '$(ZID 50)']::uuid[]); ROLLBACK;") rows"
echo "no scope set at all, through the function: $(run "BEGIN; SET LOCAL ROLE m8_module; SELECT count(*) FROM m8.zone_rule_in_sight(); ROLLBACK;") rows"
echo "another module account calls the function: $(run "BEGIN; SET LOCAL ROLE m7_module; SELECT count(*) FROM m8.zone_rule_in_sight(); ROLLBACK;")"

echo "== 2. writing a rule"
CID=$(psqlm "-At -c \"SELECT id FROM m8.control WHERE code = 'GR-CFG-300'\"")
echo "leaf writes a rule for its own zone: $(run "$AS 'leaf'; INSERT INTO m8.zone_rule (control_id, zone_id, is_bound) VALUES ('$CID', '$(ZID 40)', true) ON CONFLICT (control_id, zone_id) DO UPDATE SET is_bound = true RETURNING 'written'; ROLLBACK;")"
echo "leaf writes a rule for the zone above: $(run "$AS 'leaf'; INSERT INTO m8.zone_rule (control_id, zone_id, is_bound) VALUES ('$CID', '$(ZID 0)', true); ROLLBACK;")"
echo "leaf changes the rules of the zone above: $(run "$AS 'leaf'; WITH u AS (UPDATE m8.zone_rule SET is_bound = NOT is_bound WHERE zone_id = '$(ZID 4)' RETURNING 1) SELECT count(*) || ' rows changed' FROM u; ROLLBACK;")"

echo "== 3. what the table of changes refuses by itself"
A="BEGIN; SET LOCAL ROLE m8_module; SELECT set_config('app.actor', 'user-a', true) IS NOT NULL;"
echo "the author is taken from the transaction: $(run "$A INSERT INTO m8.control_change (control_id) VALUES ('$CID') RETURNING created_by; ROLLBACK;")"
echo "no actor in the transaction: $(run "BEGIN; SET LOCAL ROLE m8_module; INSERT INTO m8.control_change (control_id) VALUES ('$CID'); ROLLBACK;")"
echo "the author decides their own change: $(run "$A INSERT INTO m8.control_change (control_id, state) VALUES ('$CID', 'proposed'); UPDATE m8.control_change SET state = 'approved', decided_by = 'user-a' WHERE control_id = '$CID'; ROLLBACK;")"
echo "somebody else decides it: $(run "$A INSERT INTO m8.control_change (control_id, state) VALUES ('$CID', 'proposed'); WITH u AS (UPDATE m8.control_change SET state = 'approved', decided_by = 'user-b' WHERE control_id = '$CID' RETURNING 1) SELECT count(*) || ' row decided' FROM u; ROLLBACK;")"
echo "two drafts for one control: $(run "$A INSERT INTO m8.control_change (control_id) VALUES ('$CID'), ('$CID'); SELECT count(*) || ' drafts' FROM m8.control_change WHERE control_id = '$CID'; ROLLBACK;")"
echo "a second change handed in for the same control: $(run "$A INSERT INTO m8.control_change (control_id, state) VALUES ('$CID', 'proposed'); INSERT INTO m8.control_change (control_id, state) VALUES ('$CID', 'proposed'); ROLLBACK;")"
echo "a second new control handed in with the same code: $(run "$A INSERT INTO m8.control_change (code, state) VALUES ('GR-FW-900', 'proposed'); INSERT INTO m8.control_change (code, state) VALUES ('GR-FW-900', 'proposed'); ROLLBACK;")"

echo "== 3b. a draft whose author lost one of its zones"
# written as the owner so that it outlives the transactions below; removed at the end of this part
D=$(run "SET ROLE m8_owner; WITH c AS (INSERT INTO m8.control_change (control_id, created_by) VALUES ('$CID', 'user-a') RETURNING id), r AS (INSERT INTO m8.control_change_zone_rule (change_id, zone_id, is_bound) SELECT c.id, z.id, true FROM c, m8.zone z WHERE z.n IN (40, 41) RETURNING 1) SELECT id FROM c;")
echo "the draft carries: $(run "SET ROLE m8_owner; SELECT count(*) || ' rules' FROM m8.control_change_zone_rule WHERE change_id = '$D';")"
echo "the author, with only one of the two zones left, sees: $(run "$AS 'leaf'; SELECT count(*) || ' rule' FROM m8.control_change_zone_rule WHERE change_id = '$D'; ROLLBACK;")"
echo "the author clears the rules of the draft: $(run "$AS 'leaf'; DELETE FROM m8.control_change_zone_rule WHERE change_id = '$D'; SET LOCAL ROLE m8_owner; SELECT count(*) || ' rule stays, the one out of scope' FROM m8.control_change_zone_rule WHERE change_id = '$D'; ROLLBACK;")"
echo "the author throws the draft away: $(run "$AS 'leaf'; DELETE FROM m8.control_change WHERE id = '$D'; SET LOCAL ROLE m8_owner; SELECT count(*) || ' rules left of it' FROM m8.control_change_zone_rule WHERE change_id = '$D'; COMMIT;")"
echo "== 4. how long the reads take"
mk() { printf "BEGIN;\nSET LOCAL ROLE m8_module;\nSELECT set_config('app.zones', zones, true) FROM m8.caller WHERE name = '%s';\n%s\nCOMMIT;\n" "$2" "$3" > "gen/$1.sql"; }
cell() { bench "gen/$1.sql" 1 "${SECS:-3}" | sed 's/ tps, / tps /'; }
CHAIN40="ARRAY['$(ZID 40)', '$(ZID 4)', '$(ZID 0)']::uuid[]"
C1=$(psqlm "-At -c \"SELECT id FROM m8.control WHERE code = 'GR-CFG-001'\"")
for c in leaf branch top all; do
  mk "d10-golden-$c"  "$c" "SELECT count(*) FROM m8.zone_rule_in_sight(NULL, $CHAIN40);"
  mk "d10-control-$c" "$c" "SELECT count(*) FROM m8.zone_rule_in_sight('$C1', NULL);"
  mk "d10-every-$c"   "$c" "SELECT count(*) FROM m8.zone_rule_in_sight();"
  mk "d10-table-$c"   "$c" "SELECT count(*) FROM m8.zone_rule;"
done
printf '%-52s' ""; for c in leaf branch top all; do printf '%-22s' "$c"; done; echo
for q in golden control every table; do
  case $q in golden) n="every rule along the chain of one zone (function)";; control) n="every rule for one control (function)";; every) n="everything in sight (function)";; table) n="everything in scope (the table, policy only)";; esac
  printf '%-52s' "$n"; for c in leaf branch top all; do printf '%-22s' "$(cell "d10-$q-$c")"; done; echo
done
