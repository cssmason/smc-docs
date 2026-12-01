#!/usr/bin/env bash
# D16 (FEAT-0027, FEAT-0028): vulnerability findings at 3,000,000 rows. The list of FEAT-0027 (most severe first, and
# newest first without an index of its own), the findings of one weakness with three candidate indexes, the findings
# of one asset, the totals; then the findings of a set of weaknesses (the ones known to be exploited, and a large set),
# each read several ways, against a copy of the flag on every finding; then what the daily file of probabilities costs
# to take in and what a change in the list of exploited weaknesses costs. One client, 3 s per cell, callers with 1, 20,
# 100 and 1,000 zones in scope. PARTS="4 5" runs only those parts. Part 2 drops and rebuilds indexes and leaves the
# second candidate in place, which parts 4, 5 and 7 need; part 6 writes and comes last.
set -euo pipefail
cd "$(dirname "$0")"; . ./lib.sh; mkdir -p gen
[ "${SKIP_SETUP:-0}" = 1 ] || psqlf d16-setup.sql >/dev/null 2>&1
part() { case " ${PARTS:-0 1 2 3 4 5 7 6} " in *" $1 "*) return 0 ;; *) return 1 ;; esac; }
one() { psqlm "-At -c \"$1\""; }
sql() { printf 'SET client_min_messages = warning;\n%s\n' "$1" > "$STAGE/run.sql"; chmod a+r "$STAGE/run.sql"; psqlm "-At -f $STAGE/run.sql" | grep -v -e '^SET$' || true; }
W0=$(one "SELECT id FROM m16.weakness WHERE n = 0"); W5000=$(one "SELECT id FROM m16.weakness WHERE n = 5000")
mk() { # mk <file> <zones in scope> <sql> [settings for the transaction: a name switches it off, name=value sets it]
  { printf '\\set b random(0, 99)\n\\set z random(0, 999)\nBEGIN;\nSET LOCAL ROLE m16_module;\n'
    printf "SELECT set_config('app.zones', (SELECT zones FROM m16.scope_set WHERE n = %s), true);\n" "$2"
    for s in ${4:-}; do case $s in *=*) printf 'SET LOCAL %s;\n' "${s/=/ = }" ;; *) printf 'SET LOCAL %s = off;\n' "$s" ;; esac; done
    printf '%s\nCOMMIT;\n' "$3"; } > "gen/$1.sql"
}
cell() { bench "gen/$1.sql" 1 "${SECS:-3}" | sed 's/.* tps, //; s/ ms//'; }
row() { # row <label> <sql> [settings]: one cell for each scope
  local out="" n
  for n in 1 20 100 1000; do mk "d16-cell" "$n" "$2" "${3:-}"; out="$out $(printf '%9s' "$(cell d16-cell)")"; done
  printf '%-62s%s\n' "$1" "$out"
}
head4() { printf '%-62s %9s %9s %9s %9s\n' "$1 (ms per transaction)" "1 zone" "20" "100" "1,000"; }
scope() { echo "BEGIN; SET LOCAL ROLE m16_module; SELECT set_config('app.zones', (SELECT zones FROM m16.scope_set WHERE n = $1), true) IS NOT NULL;"; }
plan() { # plan <zones> <sql> [settings]: the scans the planner picked, on one line
  sql "$(scope "$1") ${3:-} EXPLAIN (COSTS OFF) $2 ROLLBACK;" 2>&1 | grep -E 'Scan|Sort|Merge|Nested|Hash' | sed 's/^ *//; s/^-> *//' | head -4 | paste -sd'|' | sed 's/|/ | /g'
}
COLS="f.id, f.asset_id, f.zone_id, f.weakness_id, f.port, f.protocol, f.component, f.path, f.state, f.severity_rank, f.severity_source, f.is_authenticated, f.source_count, f.first_seen_at, f.opened_at, f.last_seen_at"
ORD="f.severity_rank, f.first_seen_at, f.id"
ZONES="unnest(string_to_array(current_setting('app.zones', true), ',')::uuid[]) z(id)"
WALK="enable_bitmapscan enable_sort max_parallel_workers_per_gather=0"
plain()   { echo "SELECT $COLS FROM m16.$1 f WHERE f.state = 'open' ${2:-} ORDER BY $ORD LIMIT 51;"; }
perzone() { echo "SELECT f.* FROM $ZONES CROSS JOIN LATERAL (SELECT $COLS FROM m16.$1 f WHERE f.zone_id = z.id AND f.state = 'open' ${2:-} ORDER BY $ORD LIMIT 51) f ORDER BY $ORD LIMIT 51;"; }
# the same, reading only the order and the identifier of each zone's top from the index, then the 51 rows that won
keysfirst() { echo "SELECT $COLS FROM (SELECT k.id FROM $ZONES CROSS JOIN LATERAL (SELECT f.severity_rank, f.first_seen_at, f.id FROM m16.$1 f WHERE f.zone_id = z.id AND f.state = 'open' ${2:-} ORDER BY $ORD LIMIT 51) k ORDER BY k.severity_rank, k.first_seen_at, k.id LIMIT 51) top JOIN m16.$1 f ON f.id = top.id ORDER BY $ORD;"; }
upto()    { echo "SELECT count(*) FROM (SELECT 1 FROM m16.finding_detail f WHERE f.state = 'open' ${1:-} LIMIT ${2:-10001}) s;"; }

if part 0; then
echo "== 0. size"
echo "findings: $(one "SELECT count(*) || ' rows, ' || pg_size_pretty(pg_table_size('m16.finding_detail')) || ' table, ' || pg_size_pretty(pg_indexes_size('m16.finding_detail')) || ' indexes' FROM m16.finding_detail")"
one "SELECT '  ' || indexrelname || ' ' || pg_size_pretty(pg_relation_size(indexrelid)) FROM pg_stat_user_indexes WHERE schemaname = 'm16' AND relname = 'finding_detail' ORDER BY 1"
echo "open findings a caller sees, and how many of them the filters of this run keep:"
one "SELECT '  ' || zones || ' zones: ' || open || ' open; most common weakness ' || most_common || ', a rare one ' || a_rare_one || ', known exploited ' || exploited || ', top tenth ' || top_tenth FROM m16.scope_facts ORDER BY zones"
fi

if part 1; then
echo "== 1. the first page of open findings, most severe first"
head4 "no filter"
row "  as written, the planner chooses" "$(plain finding_detail)"
row "  as written, walking the index that gives the order" "$(plain finding_detail)" "$WALK"
row "  the top of each zone, merged" "$(perzone finding_detail)"
row "  the top of each zone, keys first, then the 51 rows" "$(keysfirst finding_detail)"
echo "  plans, as written: 1 zone: $(plan 1 "$(plain finding_detail)")"
echo "                     1,000 zones: $(plan 1000 "$(plain finding_detail)")"
echo "  plan, keys first, 1,000 zones: $(plan 1000 "$(keysfirst finding_detail)")"
# a caller whose only zone is one of the smallest: $(one "SELECT count(*) FROM m16.finding_detail f JOIN m16.zone z ON z.id = f.zone_id WHERE z.n = 999 AND f.state = 'open'") open findings
small() { { printf 'BEGIN;\nSET LOCAL ROLE m16_module;\n'; printf "SELECT set_config('app.zones', (SELECT id::text FROM m16.zone WHERE n = 999), true);\n"
            for s in ${2:-}; do case $s in *=*) printf 'SET LOCAL %s;\n' "${s/=/ = }" ;; *) printf 'SET LOCAL %s = off;\n' "$s" ;; esac; done
            printf '%s\nCOMMIT;\n' "$1"; } > gen/d16-cell.sql; cell d16-cell; }
echo "  one of the smallest zones ($(one "SELECT count(*) FROM m16.finding_detail f JOIN m16.zone z ON z.id = f.zone_id WHERE z.n = 999 AND f.state = 'open'") open findings): as written $(small "$(plain finding_detail)") ms, the top of the zone $(small "$(perzone finding_detail)") ms"
fi

if part 2; then
echo "== 2. the first page of the open findings of one weakness, most severe first, with one index on the weakness at a time"
weak() { # weak <label of the index>
  head4 "$1: the most common weakness"
  row "  as written" "$(plain finding_detail "AND f.weakness_id = '$W0'")"
  row "  the top of each zone, merged" "$(perzone finding_detail "AND f.weakness_id = '$W0'")"
  head4 "$1: a rare weakness"
  row "  as written" "$(plain finding_detail "AND f.weakness_id = '$W5000'")"
  row "  the top of each zone, merged" "$(perzone finding_detail "AND f.weakness_id = '$W5000'")"
  echo "  plan, as written, most common, 1 zone: $(plan 1 "$(plain finding_detail "AND f.weakness_id = '$W0'")")"
  echo "  plan, as written, most common, 1,000 zones: $(plan 1000 "$(plain finding_detail "AND f.weakness_id = '$W0'")")"
}
sql "DROP INDEX IF EXISTS m16.finding_weakness_order, m16.finding_weakness_zone_order; CREATE INDEX IF NOT EXISTS finding_weakness_zone ON m16.finding_detail (weakness_id, zone_id, id);" >/dev/null
weak "(weakness, zone, id)"
sql "DROP INDEX IF EXISTS m16.finding_weakness_zone; CREATE INDEX finding_weakness_order ON m16.finding_detail (weakness_id, state, severity_rank, first_seen_at, id, zone_id);" >/dev/null
weak "(weakness, state, order, zone)"
sql "DROP INDEX IF EXISTS m16.finding_weakness_order; CREATE INDEX finding_weakness_zone_order ON m16.finding_detail (weakness_id, zone_id, state, severity_rank, first_seen_at, id);" >/dev/null
weak "(weakness, zone, state, order)"
# the rest of the run uses the second candidate
sql "DROP INDEX IF EXISTS m16.finding_weakness_zone_order; CREATE INDEX finding_weakness_order ON m16.finding_detail (weakness_id, state, severity_rank, first_seen_at, id, zone_id); ANALYZE m16.finding_detail;" >/dev/null
fi

if part 3; then
echo "== 3. the findings of one asset, and the totals counted up to 10,001"
head4 "one of 100 assets anywhere (most lie outside a small scope)"
row "  its open findings, most severe first" "SELECT $COLS FROM m16.finding_detail f WHERE f.asset_id = (SELECT asset_id FROM m16.pick WHERE b = :b) AND f.state = 'open' ORDER BY $ORD LIMIT 51;"
head4 "how many, counted up to 10,001"
row "  no filter" "$(upto)"
row "  the most common weakness" "$(upto "AND f.weakness_id = '$W0'")"
row "  a rare weakness" "$(upto "AND f.weakness_id = '$W5000'")"
fi

# the findings of a set of weaknesses: the 200 known to be exploited, or the 2,000 in the top tenth by probability
probe()    { echo "AND (SELECT true FROM m16.weakness w WHERE w.id = f.weakness_id AND $1)"; }
joined()   { echo "SELECT $COLS FROM m16.finding_detail f JOIN m16.weakness w ON w.id = f.weakness_id WHERE f.state = 'open' AND $1 ORDER BY $ORD LIMIT 51;"; }
from_set() { echo "SELECT f.* FROM (SELECT w.id FROM m16.weakness w WHERE $1) w CROSS JOIN LATERAL (SELECT $COLS FROM m16.finding_detail f WHERE f.weakness_id = w.id AND f.state = 'open' ORDER BY $ORD LIMIT 51) f ORDER BY $ORD LIMIT 51;"; }
# the same, reading only the order and the identifier of each weakness's top from the index, then the 51 rows that won
set_keys() { echo "SELECT $COLS FROM (SELECT k.id FROM (SELECT w.id FROM m16.weakness w WHERE $1) w CROSS JOIN LATERAL (SELECT f.severity_rank, f.first_seen_at, f.id FROM m16.finding_detail f WHERE f.weakness_id = w.id AND f.state = 'open' ORDER BY $ORD LIMIT 51) k ORDER BY k.severity_rank, k.first_seen_at, k.id LIMIT 51) top JOIN m16.finding_detail f ON f.id = top.id ORDER BY $ORD;"; }
set_upto() { echo "SELECT count(*) FROM (SELECT 1 FROM m16.weakness w JOIN m16.finding_detail f ON f.weakness_id = w.id AND f.state = 'open' WHERE $1 LIMIT $2) s;"; }
ways() { # ways <condition on the weakness w>
  row "  joined, the planner chooses" "$(joined "$1")"
  row "  walking the order, asking the weakness for each finding" "$(plain finding_detail "$(probe "$1")")" "$WALK"
  row "  the top of each zone, asking the weakness for each" "$(perzone finding_detail "$(probe "$1")")"
  row "  the top of each weakness of the set, merged" "$(from_set "$1")"
  row "  the top of each weakness, keys first, then the 51 rows" "$(set_keys "$1")"
  row "  how many match, counted through the set up to 2,001" "$(set_upto "$1" 2001)"
  row "  how many match, counted through the set up to 10,001" "$(set_upto "$1" 10001)"
}
if part 4; then
echo "== 4. the first page of the open findings of the weaknesses known to be exploited ($(one "SELECT count(*) FROM m16.weakness WHERE known_exploited") of 20,000)"
head4 "the flag is on the weakness only"
ways "w.known_exploited"
echo "  plan, top of each weakness, 1 zone: $(plan 1 "$(from_set "w.known_exploited")")"
head4 "a copy of the flag on every finding, with its own index"
row "  as written" "$(plain finding_copy "AND f.is_known_exploited")"
row "  as written, walking the index that gives the order" "$(plain finding_copy "AND f.is_known_exploited")" "$WALK"
row "  the top of each zone, merged" "$(perzone finding_copy "AND f.is_known_exploited")"
row "  how many match, counted up to 10,001" "SELECT count(*) FROM (SELECT 1 FROM m16.finding_copy f WHERE f.state = 'open' AND f.is_known_exploited LIMIT 10001) s;"
fi

if part 5; then
echo "== 5. the same for a large set: the weaknesses in the top tenth by probability of exploitation (2,000 of 20,000)"
head4 "the number is on the weakness only"
ways "w.epss_percentile >= 0.9"
fi

if part 7; then
echo "== 7. the newest first (by when a finding was first seen), without an index of its own"
# the indexes hold (.., severity, first seen, id): the newest of each severity is at the end of its run, so four short
# scans backwards, one for each severity, give the newest of all once merged
NEW="f.first_seen_at DESC, f.id DESC"
RANKS="generate_series(1, 4) r(rank)"
head4 "no filter"
row "  as written (no index gives this order)" "SELECT $COLS FROM m16.finding_detail f WHERE f.state = 'open' ORDER BY $NEW LIMIT 51;"
row "  the newest of each severity, merged, walking" "SELECT f.* FROM $RANKS CROSS JOIN LATERAL (SELECT $COLS FROM m16.finding_detail f WHERE f.state = 'open' AND f.severity_rank = r.rank ORDER BY $NEW LIMIT 51) f ORDER BY $NEW LIMIT 51;" "$WALK"
row "  the newest of each severity of each zone, merged" "SELECT f.* FROM $ZONES CROSS JOIN $RANKS CROSS JOIN LATERAL (SELECT $COLS FROM m16.finding_detail f WHERE f.zone_id = z.id AND f.state = 'open' AND f.severity_rank = r.rank ORDER BY $NEW LIMIT 51) f ORDER BY $NEW LIMIT 51;"
row "  the same, keys first, then the 51 rows" "SELECT $COLS FROM (SELECT k.id FROM $ZONES CROSS JOIN $RANKS CROSS JOIN LATERAL (SELECT f.first_seen_at, f.id FROM m16.finding_detail f WHERE f.zone_id = z.id AND f.state = 'open' AND f.severity_rank = r.rank ORDER BY $NEW LIMIT 51) k ORDER BY k.first_seen_at DESC, k.id DESC LIMIT 51) top JOIN m16.finding_detail f ON f.id = top.id ORDER BY $NEW;"
head4 "the most common weakness"
row "  the newest of each severity, merged" "SELECT f.* FROM $RANKS CROSS JOIN LATERAL (SELECT $COLS FROM m16.finding_detail f WHERE f.weakness_id = '$W0' AND f.state = 'open' AND f.severity_rank = r.rank ORDER BY $NEW LIMIT 51) f ORDER BY $NEW LIMIT 51;"
echo "  plan, one weakness, 1 zone: $(plan 1 "SELECT f.* FROM $RANKS CROSS JOIN LATERAL (SELECT $COLS FROM m16.finding_detail f WHERE f.weakness_id = '$W0' AND f.state = 'open' AND f.severity_rank = r.rank ORDER BY $NEW LIMIT 51) f ORDER BY $NEW LIMIT 51;")"
fi

if part 6; then
echo "== 6. what changes cost"
lsn() { one "SELECT pg_current_wal_lsn()"; }
timed() { # timed <label> <sql>: one run, wall time and WAL written
  local a b t0 t1; a=$(lsn); t0=$(date +%s.%N); sql "$2" >/dev/null; t1=$(date +%s.%N); b=$(lsn)
  printf '%-78s %8.0f ms %10s WAL\n' "$1" "$(echo "($t1 - $t0) * 1000" | bc -l)" "$(one "SELECT pg_size_pretty(pg_wal_lsn_diff('$b', '$a'))")"
}
echo "-- a weakness joins or leaves the list of exploited ones (the most common weakness: $(one "SELECT count(*) FROM m16.finding_detail WHERE weakness_id = '$W0'") findings)"
timed "flag on the weakness only: one row" "UPDATE m16.weakness SET known_exploited = NOT known_exploited, version = version + 1 WHERE id = '$W0';"
timed "flag on the weakness only: back" "UPDATE m16.weakness SET known_exploited = NOT known_exploited, version = version + 1 WHERE id = '$W0';"
timed "copy on every finding: all its findings, in one statement" "UPDATE m16.finding_copy SET is_known_exploited = NOT is_known_exploited WHERE weakness_id = '$W0';"
timed "copy on every finding: back" "UPDATE m16.finding_copy SET is_known_exploited = NOT is_known_exploited WHERE weakness_id = '$W0';"
echo "-- the daily file of probabilities: 330,000 rows staged, 70 % with new numbers; 18,000 are about a weakness held"
RUN=$(one "SELECT uuidv7()")
UPSERT="INSERT INTO m16.intel_source_record (data_source_id, source_record_id, source_updated_at, ingest_run_id, raw, raw_hash, weakness_kind, weakness_code_key, attributes)
  SELECT (SELECT id FROM m16.source WHERE name = 'epss'), s.cve, TIMESTAMPTZ '2026-11-30 00:00+00', '$RUN', s.raw, sha256(convert_to(s.raw::text, 'UTF8')), 'cve', s.cve, s.raw
  FROM (SELECT cve, jsonb_build_object('score', score, 'percentile', percentile) AS raw FROM m16.stage WHERE %s) s
  ON CONFLICT (data_source_id, source_record_id) DO UPDATE
    SET last_seen_at = now(), ingest_run_id = EXCLUDED.ingest_run_id,
        source_updated_at = CASE WHEN m16.intel_source_record.raw_hash = EXCLUDED.raw_hash THEN m16.intel_source_record.source_updated_at ELSE EXCLUDED.source_updated_at END,
        raw = EXCLUDED.raw, attributes = EXCLUDED.attributes, raw_hash = EXCLUDED.raw_hash,
        updated_at = CASE WHEN m16.intel_source_record.raw_hash = EXCLUDED.raw_hash THEN m16.intel_source_record.updated_at ELSE now() END,
        version = m16.intel_source_record.version + CASE WHEN m16.intel_source_record.raw_hash = EXCLUDED.raw_hash THEN 0 ELSE 1 END;"
# shellcheck disable=SC2059
timed "only the identifiers of weaknesses held (18,000 source records), one statement" "BEGIN; $(printf "$UPSERT" "cve IN (SELECT code_key FROM m16.weakness WHERE kind = 'cve')") ROLLBACK;"
# shellcheck disable=SC2059
timed "every row of the file (330,000 source records), 1,000 at a time" "DO \$\$ BEGIN FOR i IN 0..329 LOOP $(printf "$UPSERT" "position > i * 1000 AND position <= (i + 1) * 1000") END LOOP; END \$\$;"
APPLY="UPDATE m16.weakness w SET epss_score = (r.attributes->>'score')::numeric, epss_percentile = (r.attributes->>'percentile')::numeric, epss_on = DATE '2026-11-30', intel_updated_at = now(), updated_at = now(), version = w.version + 1
  FROM m16.intel_source_record r
  WHERE r.weakness_kind = 'cve' AND r.weakness_code_key = w.code_key AND w.kind = 'cve' AND r.ingest_run_id = '$RUN'
    AND (w.epss_score, w.epss_percentile) IS DISTINCT FROM ((r.attributes->>'score')::numeric, (r.attributes->>'percentile')::numeric)"
timed "then: the weaknesses whose numbers moved take the new ones, one statement" "$APPLY;"
echo "   weaknesses that took new numbers: $(one "SELECT count(*) FROM m16.weakness WHERE epss_on = DATE '2026-11-30'") of 18,000 with a public identifier"
timed "the same file again the next hour (nothing moved): every row, 1,000 at a time" "DO \$\$ BEGIN FOR i IN 0..329 LOOP $(printf "$UPSERT" "position > i * 1000 AND position <= (i + 1) * 1000") END LOOP; END \$\$;"
timed "then: nothing to take" "$APPLY;"
echo "-- a weakness seen for the first time asks what is known about its identifier"
mk "d16-cell" 1000 "SELECT r.attributes FROM m16.intel_source_record r WHERE r.weakness_kind = 'cve' AND r.weakness_code_key = 'CVE-2099-' || lpad((100000 + :z)::text, 7, '0');"
printf '%-78s %8s ms\n' "the source records about one identifier" "$(cell d16-cell)"
echo "-- an asset with 200 findings of its own (and some 10 more) moves to another zone"
{ printf '\\set z random(0, 999)\nUPDATE m16.asset SET zone_id = (SELECT id FROM m16.zone WHERE n = :z) WHERE n = 0;\n'; } > gen/d16-move.sql
printf '%-78s %8s ms\n' "the asset and, through the foreign key, its findings" "$(bench gen/d16-move.sql 1 "${SECS:-3}" | sed 's/.* tps, //; s/ ms//')"
sql "VACUUM (ANALYZE) m16.finding_detail; VACUUM (ANALYZE) m16.finding_copy; VACUUM (ANALYZE) m16.weakness; VACUUM (ANALYZE) m16.intel_source_record;" >/dev/null
fi
