#!/usr/bin/env bash
# D5 (MODEL-Q01): how fast findings are registered in bulk through a function of core, new and seen again;
# batches against one call per finding; the function against writing the table directly.
set -euo pipefail
cd "$(dirname "$0")"; . ./lib.sh; mkdir -p gen
run() { printf '%s\n' "$1" > "$STAGE/run.sql"; chmod a+r "$STAGE/run.sql"; psqlm "-At -f $STAGE/run.sql"; }
[ "${SKIP_SETUP:-0}" = 1 ] || psqlf d5-setup.sql >/dev/null 2>&1
SRC="'00000000-0000-7000-8000-000000000001'"
ARR="p.k, p.t, p.z, p.a, p.s, p.sev"
stats() { run "SELECT n_tup_ins || ' ' || n_tup_upd || ' ' || n_tup_hot_upd FROM pg_stat_user_tables WHERE schemaname = 'm5' AND relname = 'finding'"; }

load() { run "SELECT m5.load_payload($1, $2, $3);" >/dev/null; }   # load <first finding number> <batches> <batch size>
measure() { # measure <label> <batches> <batch size> <role> <statement for one batch; %b is the batch number>. The payload is loaded before.
  local label=$1 batches=$2 size=$3 role=$4 stmt=$5 b
  sleep 1.2; set -- $(stats); local i0=$1 u0=$2 h0=$3
  { echo "SET ROLE $role;"; echo "SELECT clock_timestamp() AS t0, pg_current_wal_insert_lsn() AS l0 \\gset"
    for b in $(seq 0 $((batches - 1))); do echo "${stmt//%b/$b}"; done
    echo "SELECT round($((batches * size)) / extract(epoch FROM clock_timestamp() - :'t0'::timestamptz)) || ' rows per second, ' || round(pg_wal_lsn_diff(pg_current_wal_insert_lsn(), :'l0') / $((batches * size))) || ' bytes of WAL per row';"
    echo "SELECT pg_stat_force_next_flush();"; } > "$STAGE/case.sql"; chmod a+r "$STAGE/case.sql"
  local out; out=$(psqlm "-At -f $STAGE/case.sql" | grep 'rows per second')
  sleep 1.2; set -- $(stats)
  local ins=$(( $1 - i0 )) upd=$(( $2 - u0 )) hot=$(( $3 - h0 ))
  printf '%-66s %s; %s inserted, %s updated' "$label" "$out" "$ins" "$upd"
  [ "$upd" -gt 0 ] && printf ' (%s%% in place)' $(( 100 * hot / upd ))
  printf '\n'
}
FN="SELECT count(*) FROM m5.payload p, LATERAL m5.register_findings('vuln', $SRC, $ARR) r WHERE p.batch = %b;"
JSON="SELECT count(*) FROM m5.payload p, LATERAL m5.register_findings_json('vuln', $SRC, p.j) r WHERE p.batch = %b;"
LAZY="SELECT count(*) FROM m5.payload p, LATERAL m5.register_findings_lazy('vuln', $SRC, $ARR) r WHERE p.batch = %b;"
DIRECT="INSERT INTO m5.finding AS f (kind, dedup_key, title, zone_id, asset_id, subject_kind, subject_id, data_source_id, reported_severity)
  SELECT 'vuln', r.k, r.t, r.z, r.a, 'weakness', r.s, $SRC, r.sev FROM m5.payload p, unnest($ARR) AS r(k, t, z, a, s, sev) WHERE p.batch = %b
  ON CONFLICT (kind, dedup_key) DO UPDATE SET last_seen_at = now(), title = EXCLUDED.title, reported_severity = EXCLUDED.reported_severity, state = 'open', resolved_at = NULL,
    version = f.version + CASE WHEN (f.title, f.reported_severity, f.state) IS DISTINCT FROM (EXCLUDED.title, EXCLUDED.reported_severity, 'open') THEN 1 ELSE 0 END,
    updated_at = CASE WHEN (f.title, f.reported_severity, f.state) IS DISTINCT FROM (EXCLUDED.title, EXCLUDED.reported_severity, 'open') THEN now() ELSE f.updated_at END;"

echo "to start with: $(run "SELECT count(*) || ' findings, table ' || pg_size_pretty(pg_table_size('m5.finding')) || ', its 5 indexes ' || pg_size_pretty(pg_indexes_size('m5.finding')) FROM m5.finding")"

echo "== 1. who may write"
try() { { run "$1" 2>&1 || true; } | grep -o -m1 -e 'permission denied.*' -e 'ERROR:.*' -e '[0-9]* registered' || echo "no error"; }
echo "the module's role writing the table itself: $(try "SET ROLE m5_vuln; INSERT INTO m5.finding (kind, dedup_key, title, zone_id, subject_kind, subject_id, data_source_id) SELECT 'vuln', 'x', 'x', id, 'weakness', id, id FROM m5.zone LIMIT 1;")"
echo "the same role reading the table itself:     $(try "SET ROLE m5_vuln; SELECT count(*) FROM m5.finding;")"
run "SELECT m5.load_payload(5000001, 1, 3);" >/dev/null
echo "the same role through the function:         $(try "SET ROLE m5_vuln; SELECT count(*) || ' registered' FROM m5.payload p, LATERAL m5.register_findings('vuln', $SRC, $ARR) r;")"
echo "one key twice in one batch:                 $(try "SET ROLE m5_vuln; SELECT count(*) || ' registered' FROM m5.payload p, LATERAL m5.register_findings('vuln', $SRC, p.k || p.k, p.t || p.t, p.z || p.z, p.a || p.a, p.s || p.s, p.sev || p.sev) r;")"

echo "== 2. new findings, 100,000 per row of this table, one transaction per batch"
load 2000001 100 1000;  measure "through the function, arrays, batches of 1,000"       100 1000  m5_vuln  "$FN"
load 2100001 10 10000;  measure "through the function, arrays, batches of 10,000"      10  10000 m5_vuln  "$FN"
load 2200001 10 10000;  measure "through the function, one JSON array, batches of 10,000" 10 10000 m5_vuln "$JSON"
load 2300001 10 10000;  measure "written directly by the table's owner, batches of 10,000" 10 10000 m5_owner "$DIRECT"

echo "== 3. one call per finding, 100 calls per transaction, every call sent on its own (20,000 findings)"
run "SELECT string_agg(CASE WHEN (rn - 1) % 100 = 0 THEN E'BEGIN;\n' ELSE '' END || format('SELECT m5.register_finding(%L, %L, %L, %L, %L, %L, %L, %L);', 'vuln', '00000000-0000-7000-8000-000000000001', dedup_key, title, zone_id, asset_id, subject_id, reported_severity) || CASE WHEN rn % 100 = 0 THEN E'\nCOMMIT;' ELSE '' END, E'\n' ORDER BY rn)
FROM (SELECT s.*, row_number() OVER () AS rn FROM m5.sample(2400001, 2420000) s) x" > "$STAGE/rows.sql"
{ echo "SET ROLE m5_vuln;"; echo "SELECT clock_timestamp() AS t0 \\gset"; cat "$STAGE/rows.sql"; echo "SELECT round(20000 / extract(epoch FROM clock_timestamp() - :'t0'::timestamptz)) || ' rows per second';"; } > "$STAGE/rowcase.sql"; chmod a+r "$STAGE/rowcase.sql"
echo "one call per finding:                                                          $(psqlm "-At -f $STAGE/rowcase.sql" | grep 'rows per second')"

echo "== 4. findings seen again with nothing changed (only the time last seen is written), 100,000 per row, batches of 10,000"
load 1 10 10000;        measure "the first time after the load"                         10 10000 m5_vuln "$FN"
                        measure "the same findings once more"                           10 10000 m5_vuln "$FN"
                        measure "once more, written only if last seen over an hour ago" 10 10000 m5_vuln "$LAZY"
run "SELECT m5.load_payload(110001, 9, 10000); SELECT m5.load_batch(9, 2600001, 10000);" >/dev/null
                        measure "a mix: 90,000 seen again, 10,000 new"                  10 10000 m5_vuln "$FN"

echo "== 5. two sessions at once, new findings, 5 batches of 10,000 each"
run "SELECT m5.load_payload(2500001, 10, 10000);" >/dev/null
for half in "0 4" "5 9"; do
  set -- $half
  { echo "SET ROLE m5_vuln;"; for b in $(seq $1 $2); do echo "${FN//%b/$b}"; done; } > "$STAGE/half$1.sql"; chmod a+r "$STAGE/half$1.sql"
done
t0=$(date +%s.%N)
psqlm "-At -f $STAGE/half0.sql" >/dev/null & psqlm "-At -f $STAGE/half5.sql" >/dev/null & wait
awk -v a="$t0" -v b="$(date +%s.%N)" 'BEGIN{printf "both together: %d rows per second\n", 100000 / (b - a)}'
echo "at the end: $(run "SELECT count(*) || ' findings, table ' || pg_size_pretty(pg_table_size('m5.finding')) || ', its 5 indexes ' || pg_size_pretty(pg_indexes_size('m5.finding')) FROM m5.finding")"
