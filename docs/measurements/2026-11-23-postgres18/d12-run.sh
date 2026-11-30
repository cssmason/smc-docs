#!/usr/bin/env bash
# D12 (FEAT-0015): the compliance rate. What counting 1,200,000 results costs when asked, what the same numbers cost
# from counts kept for each zone and control, and what keeping them costs when results are written.
# The kept counts are written by a trigger on the results; the account of the module may only read them.
# One client, 3 s per cell, unless a line says otherwise.
set -euo pipefail
cd "$(dirname "$0")"; . ./lib.sh; mkdir -p gen
if [ "${SKIP_SETUP:-0}" != 1 ]; then psqlf d11-setup.sql >/dev/null 2>&1; psqlf d12-setup.sql >/dev/null 2>&1; fi
run() {
  printf 'SET client_min_messages = warning;\n%s\n' "$1" > "$STAGE/run.sql"; chmod a+r "$STAGE/run.sql"
  local out; out=$({ psqlm "-At -f $STAGE/run.sql" 2>&1 || true; } | grep -v -e '^BEGIN$' -e '^SET$' -e '^ROLLBACK$' -e '^COMMIT$' -e '^$')
  if grep -q 'ERROR:' <<<"$out"; then grep -m1 'ERROR:' <<<"$out" | sed -e 's/^.*ERROR: */refused: /'; else tail -1 <<<"$out"; fi
}
one() { psqlm "-At -c \"$1\""; }
cell() { bench "gen/$1.sql" 1 "${SECS:-3}" | sed 's/ tps, / tps /'; }
AS="BEGIN; SET LOCAL ROLE m9_module; SELECT set_config('app.zones', zones, true) IS NOT NULL FROM m9.caller WHERE name ="
mk() { printf "BEGIN;\nSET LOCAL ROLE m9_module;\nSELECT set_config('app.zones', zones, true) FROM m9.%s WHERE name = '%s';\n%s\nCOMMIT;\n" "${4:-caller}" "$2" "$3" > "gen/$1.sql"; }
Z40=$(one "SELECT id FROM m9.zone WHERE n = 40"); Z41=$(one "SELECT id FROM m9.zone WHERE n = 41")
P2=$(one "SELECT id FROM m9.zone WHERE n = 2"); C3=$(one "SELECT id FROM m9.control WHERE n = 3")
F1=$(one "SELECT id FROM m9.framework WHERE n = 1")
# every key the kept counts and the results disagree on
DIFF="SELECT count(*) FROM ((SELECT zone_id, control_id, rule_type, severity_rank, count(*) FILTER (WHERE outcome = 'pass' AND NOT is_observed), count(*) FILTER (WHERE outcome = 'fail' AND NOT is_observed), count(*) FILTER (WHERE outcome = 'error' AND NOT is_observed), count(*) FILTER (WHERE outcome = 'pass' AND is_observed), count(*) FILTER (WHERE outcome = 'fail' AND is_observed), count(*) FILTER (WHERE outcome = 'error' AND is_observed) FROM m9.evaluation_result GROUP BY 1, 2, 3, 4 EXCEPT SELECT * FROM m9.evaluation_result_facet) UNION ALL (SELECT * FROM m9.evaluation_result_facet EXCEPT SELECT zone_id, control_id, rule_type, severity_rank, count(*) FILTER (WHERE outcome = 'pass' AND NOT is_observed), count(*) FILTER (WHERE outcome = 'fail' AND NOT is_observed), count(*) FILTER (WHERE outcome = 'error' AND NOT is_observed), count(*) FILTER (WHERE outcome = 'pass' AND is_observed), count(*) FILTER (WHERE outcome = 'fail' AND is_observed), count(*) FILTER (WHERE outcome = 'error' AND is_observed) FROM m9.evaluation_result GROUP BY 1, 2, 3, 4)) d"

echo "== 0. size"
echo "results: $(one "SELECT count(*) || ' rows' FROM m9.evaluation_result"); kept counts: $(one "SELECT count(*) || ' rows, ' || pg_size_pretty(pg_table_size('m9.evaluation_result_facet')) || ' table, ' || pg_size_pretty(pg_indexes_size('m9.evaluation_result_facet')) || ' indexes' FROM m9.evaluation_result_facet")"
echo "at the planned size: $(one "SELECT count(*) || ' rows, ' || pg_size_pretty(pg_table_size('m9.facet_big')) || ' table, ' || pg_size_pretty(pg_indexes_size('m9.facet_big')) || ' indexes' FROM m9.facet_big")"
echo "keys the kept counts and the results disagree on: $(one "$DIFF")"

echo "== 1. who may read and write the kept counts"
for c in one twenty hundred all nobody; do
  echo "$c reads: $(run "$AS '$c'; SELECT count(*) || ' rows, ' || coalesce(sum(pass_count + fail_count + error_count), 0) || ' results counted' FROM m9.evaluation_result_facet; ROLLBACK;")"
done
echo "no scope set at all: $(run "BEGIN; SET LOCAL ROLE m9_module; SELECT count(*) || ' rows' FROM m9.evaluation_result_facet; ROLLBACK;")"
echo "the module adds a row: $(run "$AS 'all'; INSERT INTO m9.evaluation_result_facet (zone_id, control_id, rule_type, severity_rank, pass_count) VALUES ('$Z40', '$C3', 'cfg', 1, 5); ROLLBACK;")"
echo "the module changes a count: $(run "$AS 'all'; UPDATE m9.evaluation_result_facet SET fail_count = 0; ROLLBACK;")"
echo "the module removes rows: $(run "$AS 'all'; DELETE FROM m9.evaluation_result_facet; ROLLBACK;")"
echo "the module, one zone in scope, writes a result of that zone, and the counts follow: $(run "$AS 'one'; UPDATE m9.evaluation_result SET outcome = 'fail' WHERE zone_id = '$Z40' AND control_id = '$C3' AND outcome = 'pass'; SELECT 'pass ' || pass_count || ', fail ' || fail_count FROM m9.evaluation_result_facet WHERE zone_id = '$Z40' AND control_id = '$C3'; ROLLBACK;")"
echo "a count that would go below zero: $(run "BEGIN; SET LOCAL ROLE m9_owner; UPDATE m9.evaluation_result_facet SET pass_count = 0 WHERE zone_id = '$Z40' AND control_id = '$C3'; SET LOCAL ROLE m9_module; SELECT set_config('app.zones', zones, true) IS NOT NULL FROM m9.caller WHERE name = 'all'; DELETE FROM m9.evaluation_result WHERE zone_id = '$Z40' AND control_id = '$C3' AND outcome = 'pass'; ROLLBACK;")"

echo "== 2. the rate, counted from the results when asked, and from the kept counts"
SIX="coalesce(sum(pass_count), 0), coalesce(sum(fail_count), 0), coalesce(sum(error_count), 0), coalesce(sum(observed_pass_count), 0), coalesce(sum(observed_fail_count), 0), coalesce(sum(observed_error_count), 0)"
SUMS="sum(pass_count) AS pass_count, sum(fail_count) AS fail_count, sum(error_count) AS error_count, sum(observed_pass_count) AS observed_pass_count, sum(observed_fail_count) AS observed_fail_count, sum(observed_error_count) AS observed_error_count"
RATE="(sum(pass_count)::numeric / nullif(sum(pass_count) + sum(fail_count), 0)) ASC NULLS LAST, sum(fail_count) DESC"
SCOPE="((SELECT string_to_array(current_setting('app.zones', true), ',')::uuid[])::uuid[])"
tree() { # tree <zone table> <where the rows start>: every zone under a row, with the row it sits under
  echo "WITH RECURSIVE tree AS (SELECT id AS top, id FROM m9.$1 WHERE $2 UNION ALL SELECT t.top, z.id FROM tree t JOIN m9.$1 z ON z.parent_id = t.id)"
}
reads() { # reads <prefix> <facet> <zone table> <control table> <mapping table> <caller table> <a control> <a zone to open>
  local p=$1 f=$2 z=$3 ct=$4 m=$5 cl=$6 ctl=$7 open=$8
  for c in one twenty hundred all; do
    mk "$p-total-$c" "$c" "SELECT $SIX FROM m9.$f;" "$cl"
    mk "$p-type-$c" "$c" "SELECT rule_type, $SIX FROM m9.$f GROUP BY 1;" "$cl"
    mk "$p-control-$c" "$c" "SELECT f.control_id, c.code, $SIX FROM m9.$f f JOIN m9.$ct c ON c.id = f.control_id GROUP BY 1, 2 ORDER BY $RATE, f.control_id LIMIT 51;" "$cl"
    mk "$p-zone-$c" "$c" "SELECT f.zone_id, z.name, $SIX FROM m9.$f f JOIN m9.$z z ON z.id = f.zone_id GROUP BY 1, 2 ORDER BY $RATE, f.zone_id LIMIT 51;" "$cl"
    mk "$p-onecontrol-$c" "$c" "SELECT f.zone_id, z.name, $SIX FROM m9.$f f JOIN m9.$z z ON z.id = f.zone_id WHERE f.control_id = '$ctl' GROUP BY 1, 2 ORDER BY $RATE, f.zone_id LIMIT 51;" "$cl"
    mk "$p-env-$c" "$c" "SELECT $SIX FROM m9.$f f JOIN m9.$z z ON z.id = f.zone_id WHERE z.environment = 'cloud';" "$cl"
    mk "$p-within-$c" "$c" "$(tree "$z" "id = '$open'") SELECT $SIX FROM m9.$f f WHERE f.zone_id IN (SELECT id FROM tree);" "$cl"
    mk "$p-treetop-$c" "$c" "$(tree "$z" "parent_id IS NULL"), seen AS (SELECT top FROM tree WHERE id = ANY ($SCOPE) GROUP BY 1), per_zone AS (SELECT zone_id, rule_type, $SUMS FROM m9.$f GROUP BY 1, 2) SELECT s.top, p.rule_type, $SIX FROM seen s JOIN tree t ON t.top = s.top LEFT JOIN per_zone p ON p.zone_id = t.id GROUP BY 1, 2;" "$cl"
    mk "$p-treeopen-$c" "$c" "$(tree "$z" "parent_id = '$open'"), seen AS (SELECT top FROM tree WHERE id = ANY ($SCOPE) GROUP BY 1), per_zone AS (SELECT zone_id, rule_type, $SUMS FROM m9.$f WHERE zone_id = ANY (ARRAY(SELECT id FROM tree)) GROUP BY 1, 2) SELECT s.top, p.rule_type, $SIX FROM seen s JOIN tree t ON t.top = s.top LEFT JOIN per_zone p ON p.zone_id = t.id GROUP BY 1, 2;" "$cl"
    mk "$p-framework-$c" "$c" "WITH per_control AS (SELECT control_id, $SUMS FROM m9.$f GROUP BY 1), pairs AS (SELECT DISTINCT r.framework_id, m.control_id FROM m9.$m m JOIN m9.requirement r ON r.id = m.requirement_id) SELECT p.framework_id, $SIX FROM pairs p JOIN per_control USING (control_id) GROUP BY 1;" "$cl"
    mk "$p-requirement-$c" "$c" "WITH RECURSIVE sub AS (SELECT id AS root, id FROM m9.requirement WHERE framework_id = '$F1' AND (leaf IS NULL OR g < 5) UNION ALL SELECT s.root, r.id FROM sub s JOIN m9.requirement r ON r.parent_id = s.id), pairs AS (SELECT DISTINCT s.root, m.control_id FROM sub s JOIN m9.$m m ON m.requirement_id = s.id), per_control AS (SELECT control_id, $SUMS FROM m9.$f GROUP BY 1) SELECT p.root, $SIX FROM pairs p JOIN per_control USING (control_id) GROUP BY 1;" "$cl"
    mk "$p-severity-$c" "$c" "SELECT severity_rank, sum(fail_count) FROM m9.$f GROUP BY 1 HAVING sum(fail_count) > 0 ORDER BY 2 DESC;" "$cl"
  done
}
names() {
  case $1 in
    total) echo "the rate of everything the caller sees";; type) echo "by rule type";;
    control) echo "by control, the lowest rate first, 50 of them";; zone) echo "by zone, the lowest rate first, 50 of them";;
    onecontrol) echo "one control, by zone, the lowest rate first";; env) echo "the rate of the zones of one environment";;
    within) echo "the rate of one zone and the zones under it";;
    treetop) echo "the tree: the zones at the top, each with all under it, by rule type";;
    treeopen) echo "the tree: the zones under one zone, the same way";;
    framework) echo "by framework";; requirement) echo "by requirement: 55 of one framework, each with those under it";;
    severity) echo "how many fail, by severity";;
  esac
}
for c in one twenty hundred all; do
  mk "d12-scan-total-$c" "$c" "SELECT count(*) FILTER (WHERE outcome = 'pass'), count(*) FILTER (WHERE outcome = 'fail'), count(*) FILTER (WHERE outcome = 'error') FROM m9.evaluation_result WHERE NOT is_observed;"
  mk "d12-scan-control-$c" "$c" "SELECT control_id, count(*) FILTER (WHERE outcome = 'pass'), count(*) FILTER (WHERE outcome = 'fail'), count(*) FILTER (WHERE outcome = 'error') FROM m9.evaluation_result WHERE NOT is_observed GROUP BY 1;"
  mk "d12-scan-severity-$c" "$c" "SELECT severity_rank, count(*) FROM m9.evaluation_result WHERE outcome = 'fail' AND NOT is_observed GROUP BY 1 ORDER BY 2 DESC;"
  mk "d12-scan-reason-$c" "$c" "SELECT error_reason, count(*) FROM m9.evaluation_result WHERE outcome = 'error' AND NOT is_observed GROUP BY 1 ORDER BY 2 DESC;"
done
printf '%-66s' ""; for c in one twenty hundred all; do printf '%-22s' "$c"; done; echo
for q in total control severity reason; do
  case $q in total) n="from the results: the rate of everything the caller sees";; control) n="from the results: by control";;
    severity) n="from the results: how many fail, by severity";; reason) n="from the results: how many not evaluated, by reason";; esac
  printf '%-66s' "$n"; for c in one twenty hundred all; do printf '%-22s' "$(cell "d12-scan-$q-$c")"; done; echo
done
reads d12-k evaluation_result_facet zone control mapping caller "$C3" "$P2"
for q in total type control zone onecontrol env within treetop treeopen framework requirement severity; do
  printf '%-66s' "kept: $(names $q)"; for c in one twenty hundred all; do printf '%-22s' "$(cell "d12-k-$q-$c")"; done; echo
done

echo "== 3. the same from the kept counts at the planned size (285,000 rows: 950 zones with devices, 300 controls)"
BC=$(one "SELECT id FROM m9.control_big WHERE n = 3"); BP=$(one "SELECT id FROM m9.zone_big WHERE n = 2")
reads d12-b facet_big zone_big control_big mapping_big caller_big "$BC" "$BP"
printf '%-66s' ""; for c in one twenty hundred all; do printf '%-22s' "$c"; done; echo
for q in total type control zone onecontrol env within treetop treeopen framework requirement severity; do
  printf '%-66s' "$(names $q)"; for c in one twenty hundred all; do printf '%-22s' "$(cell "d12-b-$q-$c")"; done; echo
done

echo "== 4. what keeping the counts costs when results are written (the job, every zone named)"
JOB="BEGIN;
SET LOCAL ROLE m9_module;
SELECT set_config('app.zones', zones, true) FROM m9.caller WHERE name = 'all';"
UPSERT="INSERT INTO m9.evaluation_result AS r (asset_id, control_id, zone_id, control_code, control_version, severity_rank, rule_type, outcome, evidence_count)
SELECT d.id, c.id, d.zone_id, c.code, 1 + c.n % 3, c.severity_rank, c.rule_type, CASE WHEN c.n % 10 = :k THEN 'fail' ELSE 'pass' END, CASE WHEN c.n % 10 = :k THEN 1 ELSE 0 END FROM m9.device d CROSS JOIN m9.control c WHERE d.n = :d
ON CONFLICT (asset_id, control_id) DO UPDATE SET outcome = EXCLUDED.outcome, evidence_count = EXCLUDED.evidence_count, outcome_changed_at = now()
  WHERE r.outcome <> EXCLUDED.outcome;"
cat > gen/d12-same.sql <<EOF
$JOB
\\set d random(1, 20000)
SELECT count(*) FROM m9.evaluation_result r JOIN m9.device d ON r.asset_id = d.id WHERE d.n = :d;
UPDATE m9.config_snapshot s SET evaluated_at = now(), pending_since = NULL FROM m9.device d WHERE d.n = :d AND s.asset_id = d.id;
COMMIT;
EOF
cat > gen/d12-upsert.sql <<EOF
$JOB
\\set d random(1, 20000)
\\set k random(0, 9)
$UPSERT
UPDATE m9.config_snapshot s SET evaluated_at = now(), pending_since = NULL FROM m9.device d WHERE d.n = :d AND s.asset_id = d.id;
COMMIT;
EOF
cat > gen/d12-evidence.sql <<EOF
$JOB
\\set d random(1, 20000)
UPDATE m9.evaluation_result r SET evidence_count = r.evidence_count FROM m9.device d WHERE d.n = :d AND r.asset_id = d.id AND r.outcome = 'fail';
COMMIT;
EOF
cat > gen/d12-move.sql <<EOF
$JOB
\\set d random(1, 20000)
\\set z random(40, 399)
UPDATE m9.config_snapshot s SET zone_id = z.id FROM m9.device d, m9.zone z WHERE d.n = :d AND z.n = :z AND s.asset_id = d.id;
UPDATE m9.evaluation_result r SET zone_id = z.id FROM m9.device d, m9.zone z WHERE d.n = :d AND z.n = :z AND r.asset_id = d.id;
COMMIT;
EOF
cat > gen/d12-new.sql <<EOF
$JOB
\\set z random(40, 399)
\\set a random(1, 2000000000)
INSERT INTO m9.evaluation_result (asset_id, control_id, zone_id, control_code, control_version, severity_rank, rule_type, outcome)
SELECT md5((:a)::text)::uuid, c.id, z.id, c.code, 1, c.severity_rank, c.rule_type, CASE WHEN c.n % 10 = 0 THEN 'fail' ELSE 'pass' END FROM m9.control c, m9.zone z WHERE z.n = :z;
DELETE FROM m9.evaluation_result WHERE asset_id = md5((:a)::text)::uuid;
COMMIT;
EOF
# the devices of one zone: n = 360, 720, ... (55 of them); every client changes results of that zone
cat > gen/d12-samezone.sql <<EOF
$JOB
\\set i random(1, 55)
\\set d :i * 360
\\set k random(0, 9)
$UPSERT
COMMIT;
EOF
# devices of two zones swap places, in both directions at once
cat > gen/d12-swap.sql <<EOF
$JOB
\\set i random(1, 55)
\\set j random(0, 1)
\\set d :i * 360 + :j
UPDATE m9.evaluation_result r SET zone_id = CASE WHEN r.zone_id = '$Z40' THEN '$Z41'::uuid ELSE '$Z40'::uuid END FROM m9.device d WHERE d.n = :d AND r.asset_id = d.id;
COMMIT;
EOF
full() { # full <file> <clients> <seconds>: tps, latency, and what pgbench says failed
  cp "gen/$1.sql" "$STAGE/"; chmod a+r "$STAGE/$1.sql"
  as_pg "$PGBIN/pgbench -n -p $PGPORT -U $PGSUPER -f $STAGE/$1.sql -c $2 -j $2 -T $3 --max-tries=5 $MDB" 2>&1 \
    | awk '/latency average/{lat=$4} /^tps = /{tps=$3} /number of failed transactions/{failed=$5} /number of transactions retried/{retried=$5} END{printf "%.0f tps, %.3f ms, %s failed, %s retried\n", tps, lat, failed, retried}'
}
# the same script with the triggers off; the kept counts are wrong afterwards and are counted again from the results
RECOUNT="TRUNCATE m9.evaluation_result_facet; INSERT INTO m9.evaluation_result_facet SELECT zone_id, control_id, rule_type, severity_rank, count(*) FILTER (WHERE outcome = 'pass' AND NOT is_observed), count(*) FILTER (WHERE outcome = 'fail' AND NOT is_observed), count(*) FILTER (WHERE outcome = 'error' AND NOT is_observed), count(*) FILTER (WHERE outcome = 'pass' AND is_observed), count(*) FILTER (WHERE outcome = 'fail' AND is_observed), count(*) FILTER (WHERE outcome = 'error' AND is_observed) FROM m9.evaluation_result GROUP BY 1, 2, 3, 4"
notrigger() {
  psqlm "-c 'ALTER TABLE m9.evaluation_result DISABLE TRIGGER USER'" >/dev/null
  cell "$1"
  psqlm "-c 'ALTER TABLE m9.evaluation_result ENABLE TRIGGER USER'" >/dev/null
  [ "${2:-}" = keep ] || { printf '%s;\n' "$RECOUNT" > "$STAGE/recount.sql"; chmod a+r "$STAGE/recount.sql"; psqlm "-f $STAGE/recount.sql" >/dev/null; }
}
both() { local off on; off=$(notrigger "$2"); on=$(cell "$2"); printf '%-84s%-24s%s\n' "$1" "$off" "$on"; }
printf '%-84s%-24s%s\n' "" "without the trigger" "with it"
both "a device evaluated again, nothing changed (60 results read, none written):" d12-same
both "a device evaluated again, results rewritten, no outcome differs (evidence only):" d12-evidence
both "a device evaluated again, some outcomes differ (60 rows offered):" d12-upsert
both "a device moves to another zone (1 snapshot, 60 results):" d12-move
both "a new device and its removal (60 results written, then deleted):" d12-new
echo "keys the kept counts and the results disagree on, after the runs with the trigger: $(one "$DIFF")"
echo "the trigger off for 3 s of devices with outcomes that differ: $(notrigger d12-upsert keep)"
echo "keys wrong after that: $(one "$DIFF")"
echo "put right zone by zone, as the module: $(run "$AS 'all'; SELECT count(*) FILTER (WHERE n > 0) || ' zones had differences, ' || sum(n) || ' rows' FROM (SELECT m9.evaluation_result_facet_rebuild(id) AS n FROM m9.zone) t; COMMIT;")"
echo "keys wrong after that: $(one "$DIFF")"
cat > gen/d12-rebuild.sql <<EOF
$JOB
\\set z random(40, 399)
SELECT m9.evaluation_result_facet_rebuild(id) FROM m9.zone WHERE n = :z;
COMMIT;
EOF
echo "one zone counted again and compared (about 3,300 results), nothing to put right: $(cell d12-rebuild)"
echo "8 clients, every one on a device of the same zone, outcomes differ each time: $(full d12-samezone 8 5)"
echo "8 clients, devices anywhere, outcomes differ each time:                       $(full d12-upsert 8 5)"
echo "8 clients, devices of two zones moving to the other zone and back:             $(full d12-swap 8 5)"
echo "keys the kept counts and the results disagree on, after all of it: $(one "$DIFF")"
echo "kept counts after the writes: $(one "SELECT count(*) || ' rows, ' || pg_size_pretty(pg_table_size('m9.evaluation_result_facet')) || ' table, ' || pg_size_pretty(pg_indexes_size('m9.evaluation_result_facet')) || ' indexes' FROM m9.evaluation_result_facet")"
