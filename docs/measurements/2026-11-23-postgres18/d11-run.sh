#!/usr/bin/env bash
# D11 (FEAT-0013): evaluation results at 1,200,000 rows. What the policy lets through, how long the lists of the
# specification take for a caller with one zone, twenty zones and every zone, and what writing costs: a device
# evaluated again, a device that moves to another zone, the job picking what waits.
# One client, 3 s per cell.
set -euo pipefail
cd "$(dirname "$0")"; . ./lib.sh; mkdir -p gen
[ "${SKIP_SETUP:-0}" = 1 ] || psqlf d11-setup.sql >/dev/null 2>&1
run() {
  printf 'SET client_min_messages = warning;\n%s\n' "$1" > "$STAGE/run.sql"; chmod a+r "$STAGE/run.sql"
  local out; out=$({ psqlm "-At -f $STAGE/run.sql" 2>&1 || true; } | grep -v -e '^BEGIN$' -e '^SET$' -e '^ROLLBACK$' -e '^COMMIT$' -e '^$')
  if grep -q 'ERROR:' <<<"$out"; then grep -m1 'ERROR:' <<<"$out" | sed -e 's/^.*ERROR: */refused: /'; else tail -1 <<<"$out"; fi
}
AS="BEGIN; SET LOCAL ROLE m9_module; SELECT set_config('app.zones', zones, true) IS NOT NULL FROM m9.caller WHERE name ="
one() { psqlm "-At -c \"$1\""; }
Z40=$(one "SELECT id FROM m9.zone WHERE n = 40"); Z41=$(one "SELECT id FROM m9.zone WHERE n = 41")
D40=$(one "SELECT id FROM m9.device WHERE n = 360"); D41=$(one "SELECT id FROM m9.device WHERE n = 361")
C1=$(one "SELECT id FROM m9.control WHERE n = 1"); C3=$(one "SELECT id FROM m9.control WHERE n = 3")

echo "== 0. size"
echo "results: $(one "SELECT count(*) || ' rows, ' || pg_size_pretty(pg_table_size('m9.evaluation_result')) || ' table, ' || pg_size_pretty(pg_indexes_size('m9.evaluation_result')) || ' indexes' FROM m9.evaluation_result")"
echo "by outcome: $(one "SELECT string_agg(outcome || ' ' || n, ', ' ORDER BY outcome) FROM (SELECT outcome, count(*) n FROM m9.evaluation_result GROUP BY 1) t")"
one "SELECT '  ' || indexrelname || ' ' || pg_size_pretty(pg_relation_size(indexrelid)) FROM pg_stat_user_indexes WHERE schemaname = 'm9' AND relname = 'evaluation_result' ORDER BY 1"

echo "== 1. what a caller reads, of 1,200,000 results and 20,000 snapshots"
for c in one twenty hundred all nobody; do
  echo "$c: $(run "$AS '$c'; SELECT (SELECT count(*) FROM m9.evaluation_result) || ' results, ' || (SELECT count(*) FROM m9.config_snapshot) || ' snapshots'; ROLLBACK;")"
done
echo "no scope set at all: $(run "BEGIN; SET LOCAL ROLE m9_module; SELECT count(*) || ' results' FROM m9.evaluation_result; ROLLBACK;")"
echo "one zone, a result of a device in the zone next to it, by its id: $(run "$AS 'one'; SELECT count(*) || ' rows' FROM m9.evaluation_result WHERE asset_id = '$D41'; ROLLBACK;")"

echo "== 2. what writing is refused"
echo "one zone writes a result for its own device: $(run "$AS 'one'; UPDATE m9.evaluation_result SET evidence_count = evidence_count WHERE asset_id = '$D40' AND control_id = '$C1' RETURNING 'written'; ROLLBACK;")"
echo "one zone writes a result into the zone next to it: $(run "$AS 'one'; INSERT INTO m9.evaluation_result (asset_id, control_id, zone_id, control_code, control_version, severity_rank, rule_type, outcome) VALUES (uuidv7(), '$C1', '$Z41', 'GR-CFG-001', 1, 1, 'cfg', 'pass'); ROLLBACK;")"
echo "one zone moves its result to the zone next to it: $(run "$AS 'one'; UPDATE m9.evaluation_result SET zone_id = '$Z41' WHERE asset_id = '$D40' AND control_id = '$C1'; ROLLBACK;")"
echo "the job, with every zone named, moves a device and its results: $(run "$AS 'all'; WITH s AS (UPDATE m9.config_snapshot SET zone_id = '$Z41' WHERE asset_id = '$D40' RETURNING 1), r AS (UPDATE m9.evaluation_result SET zone_id = '$Z41' WHERE asset_id = '$D40' RETURNING 1) SELECT (SELECT count(*) FROM s) || ' snapshot, ' || (SELECT count(*) FROM r) || ' results'; ROLLBACK;")"
echo "a second result for the same device and control: $(run "$AS 'all'; INSERT INTO m9.evaluation_result (asset_id, control_id, zone_id, control_code, control_version, severity_rank, rule_type, outcome) VALUES ('$D40', '$C1', '$Z40', 'GR-CFG-001', 1, 1, 'cfg', 'pass'); ROLLBACK;")"

echo "== 3. how long the lists take (first page of 50, one more row read to know there is a next page)"
cell() { bench "gen/$1.sql" 1 "${SECS:-3}" | sed 's/ tps, / tps /'; }
mk() { printf "BEGIN;\nSET LOCAL ROLE m9_module;\nSELECT set_config('app.zones', zones, true) FROM m9.caller WHERE name = '%s';\n%s\nCOMMIT;\n" "$2" "$3" > "gen/$1.sql"; }
# the same, with bitmap scans turned off for the transaction: the planner then walks the index that gives the order
mkoff() { printf "BEGIN;\nSET LOCAL ROLE m9_module;\nSET LOCAL enable_bitmapscan = off;\nSELECT set_config('app.zones', zones, true) FROM m9.caller WHERE name = '%s';\n%s\nCOMMIT;\n" "$2" "$3" > "gen/$1.sql"; }
COLS="r.id, r.asset_id, r.control_id, r.zone_id, r.control_code, r.control_version, r.severity_rank, r.rule_type, r.outcome, r.error_reason, r.is_observed, r.outcome_changed_at, r.evidence_count, r.finding_id"
ORD="r.severity_rank, r.control_code, r.id"
# the top of each zone of the scope, merged
ZONES="unnest(string_to_array(current_setting('app.zones', true), ',')::uuid[]) z(id)"
perzone() { echo "SELECT r.* FROM $ZONES CROSS JOIN LATERAL (SELECT $COLS FROM m9.evaluation_result r WHERE r.zone_id = z.id $1 ORDER BY $ORD LIMIT 51) r ORDER BY $ORD LIMIT 51;"; }
for c in one twenty hundred all; do
  mk "d11-fail-$c"     "$c" "SELECT $COLS FROM m9.evaluation_result r WHERE r.outcome = 'fail' ORDER BY $ORD LIMIT 51;"
  mkoff "d11-ofail-$c" "$c" "SELECT $COLS FROM m9.evaluation_result r WHERE r.outcome = 'fail' ORDER BY $ORD LIMIT 51;"
  mk "d11-zfail-$c"    "$c" "$(perzone "AND r.outcome = 'fail'")"
  mk "d11-error-$c"    "$c" "SELECT $COLS FROM m9.evaluation_result r WHERE r.outcome = 'error' ORDER BY $ORD LIMIT 51;"
  mk "d11-zerror-$c"   "$c" "$(perzone "AND r.outcome = 'error'")"
  mk "d11-every-$c"    "$c" "SELECT $COLS FROM m9.evaluation_result r ORDER BY $ORD LIMIT 51;"
  mk "d11-zevery-$c"   "$c" "$(perzone "")"
  mk "d11-recent-$c"   "$c" "SELECT $COLS FROM m9.evaluation_result r ORDER BY r.outcome_changed_at DESC, r.id LIMIT 51;"
  mk "d11-control-$c"  "$c" "SELECT $COLS FROM m9.evaluation_result r WHERE r.control_id = '$C3' AND r.outcome = 'fail' ORDER BY r.id LIMIT 51;"
  mkoff "d11-ocontrol-$c" "$c" "SELECT $COLS FROM m9.evaluation_result r WHERE r.control_id = '$C3' AND r.outcome = 'fail' ORDER BY r.id LIMIT 51;"
  mk "d11-zcontrol-$c" "$c" "SELECT r.* FROM $ZONES CROSS JOIN LATERAL (SELECT $COLS FROM m9.evaluation_result r WHERE r.zone_id = z.id AND r.outcome = 'fail' AND r.control_id = '$C3' ORDER BY r.id LIMIT 51) r ORDER BY r.id LIMIT 51;"
  mk "d11-device-$c"   "$c" "SELECT $COLS FROM m9.evaluation_result r WHERE r.asset_id = '$D40' ORDER BY $ORD LIMIT 51;"
  mk "d11-count-$c"    "$c" "SELECT count(*) FROM (SELECT 1 FROM m9.evaluation_result WHERE outcome = 'fail' LIMIT 10001) t;"
  mk "d11-zcount-$c"   "$c" "SELECT count(*) FROM (SELECT 1 FROM $ZONES CROSS JOIN LATERAL (SELECT 1 FROM m9.evaluation_result r WHERE r.zone_id = z.id AND r.outcome = 'fail' LIMIT 10001) r LIMIT 10001) t;"
  mk "d11-countall-$c" "$c" "SELECT count(*) FROM (SELECT 1 FROM m9.evaluation_result LIMIT 10001) t;"
  mk "d11-detail-$c"   "$c" "SELECT * FROM m9.evaluation_result WHERE id = (SELECT id FROM m9.evaluation_result WHERE asset_id = '$D40' AND control_id = '$C3');"
done
printf '%-62s' ""; for c in one twenty hundred all; do printf '%-22s' "$c"; done; echo
for q in fail ofail zfail error zerror every zevery recent control ocontrol zcontrol device count zcount countall detail; do
  case $q in
    fail) n="fails, the most severe first: in order, whole table";; ofail) n="fails, in order, whole table, bitmap scans off";; zfail) n="fails, the most severe first: top of each zone, merged";;
    error) n="not evaluated, most severe first: in order, whole table";; zerror) n="not evaluated, most severe first: top of each zone";;
    every) n="every result, most severe first: in order, whole table";; zevery) n="every result, most severe first: top of each zone";;
    recent) n="every result, outcome changed last first";;
    control) n="the fails of one control: in order, whole table";; ocontrol) n="the fails of one control: in order, bitmap scans off";; zcontrol) n="the fails of one control: top of each zone, merged";; device) n="the results of one device (in the zone of 'one')";;
    count) n="how many fails, counted up to 10,001";; zcount) n="how many fails, up to 10,001, zone by zone";; countall) n="how many results, counted up to 10,001";; detail) n="one result with its evidence";;
  esac
  printf '%-62s' "$n"; for c in one twenty hundred all; do printf '%-22s' "$(cell "d11-$q-$c")"; done; echo
done

echo "== 4. how long writing takes (the job, every zone named)"
JOB="BEGIN;\nSET LOCAL ROLE m9_module;\nSELECT set_config('app.zones', zones, true) FROM m9.caller WHERE name = 'all';\n"
# a device evaluated again, nothing changed: its 60 results are compared and left alone, the snapshot gets the time
printf "$JOB\\\\set d random(1, 20000)\nSELECT count(*) FROM m9.evaluation_result r JOIN m9.device d ON r.asset_id = d.id WHERE d.n = :d;\nUPDATE m9.config_snapshot s SET evaluated_at = now(), pending_since = NULL FROM m9.device d WHERE d.n = :d AND s.asset_id = d.id;\nCOMMIT;\n" > gen/d11-same.sql
# a device evaluated again, six outcomes differ: 60 rows offered, only the ones that differ are rewritten
printf "$JOB\\\\set d random(1, 20000)\n\\\\set k random(0, 9)\nINSERT INTO m9.evaluation_result AS r (asset_id, control_id, zone_id, control_code, control_version, severity_rank, rule_type, outcome, evidence_count)\nSELECT d.id, c.id, d.zone_id, c.code, 1 + c.n %% 3, c.severity_rank, c.rule_type, CASE WHEN c.n %% 10 = :k THEN 'fail' ELSE 'pass' END, CASE WHEN c.n %% 10 = :k THEN 1 ELSE 0 END FROM m9.device d CROSS JOIN m9.control c WHERE d.n = :d\nON CONFLICT (asset_id, control_id) DO UPDATE SET outcome = EXCLUDED.outcome, evidence_count = EXCLUDED.evidence_count, outcome_changed_at = now()\n  WHERE r.outcome <> EXCLUDED.outcome;\nUPDATE m9.config_snapshot s SET evaluated_at = now(), pending_since = NULL FROM m9.device d WHERE d.n = :d AND s.asset_id = d.id;\nCOMMIT;\n" > gen/d11-upsert.sql
# a device moves to another zone: its snapshot and its 60 results follow
printf "$JOB\\\\set d random(1, 20000)\n\\\\set z random(40, 399)\nUPDATE m9.config_snapshot s SET zone_id = z.id FROM m9.device d, m9.zone z WHERE d.n = :d AND z.n = :z AND s.asset_id = d.id;\nUPDATE m9.evaluation_result r SET zone_id = z.id FROM m9.device d, m9.zone z WHERE d.n = :d AND z.n = :z AND r.asset_id = d.id;\nCOMMIT;\n" > gen/d11-move.sql
# the job takes the 50 snapshots that wait longest; nobody else gets the same ones
printf "$JOB""SELECT id FROM m9.config_snapshot WHERE pending_since IS NOT NULL ORDER BY pending_since LIMIT 50 FOR UPDATE SKIP LOCKED;\nCOMMIT;\n" > gen/d11-pick.sql
echo "a device evaluated again, nothing changed (60 results read, 1 snapshot written): $(cell d11-same)"
echo "a device evaluated again, some outcomes differ (60 rows offered):                 $(cell d11-upsert)"
echo "a device moves to another zone (1 snapshot, 60 results):                         $(cell d11-move)"
echo "the job picks the 50 that wait longest, of 1,000 waiting:                        $(cell d11-pick)"
echo "two jobs at once get different snapshots: $(run "BEGIN; SET LOCAL ROLE m9_module; SELECT set_config('app.zones', zones, true) IS NOT NULL FROM m9.caller WHERE name = 'all'; SELECT count(*) || ' picked by the first' FROM (SELECT id FROM m9.config_snapshot WHERE pending_since IS NOT NULL ORDER BY pending_since LIMIT 50 FOR UPDATE SKIP LOCKED) t; ROLLBACK;")"
echo "after the writes: $(one "SELECT pg_size_pretty(pg_table_size('m9.evaluation_result')) || ' table, ' || pg_size_pretty(pg_indexes_size('m9.evaluation_result')) || ' indexes'")"
