#!/usr/bin/env bash
# D28 (FEAT-0039): the vulnerability findings of D16 by the criticality of their asset (run d16-run.sh first).
# Asked: a page of the open findings on assets of a given criticality, the most severe first, and how many there are,
# (A) joining the asset when the list is read, four ways: as the planner likes, zone by zone in the order of the list
# asking for the asset of each finding, starting from the assets, and in the order of the whole list; (B) from a copy of the criticality kept on every
# finding, with an index that starts with it; the same list ordered by the criticality first, with a condition on
# the severity as well, and the newest first; then what keeping the copy costs when assets change criticality and
# what filling it the first time costs.
# One client, 3 s per cell after 1 s that is not counted, callers with 1, 20, 100 and 1,000 zones in scope. Criticality 1 is 2% of the assets,
# 1 and 2 together 10%, 3 is 30%. Part 3 uses a second criticality in which the critical assets sit together in one
# zone out of twenty. Part 6 writes, inside transactions that are rolled back, and comes last.
set -euo pipefail
cd "$(dirname "$0")"; . ./lib.sh; mkdir -p gen
[ "${SKIP_SETUP:-0}" = 1 ] || psqlf d28-setup.sql >/dev/null 2>&1
part() { case " ${PARTS:-0 1 2 3 4 5 7 8 9 6} " in *" $1 "*) return 0 ;; *) return 1 ;; esac; }
one() { psqlm "-At -c \"$1\""; }
sql() { printf 'SET client_min_messages = warning;\n%s\n' "$1" > "$STAGE/run.sql"; chmod a+r "$STAGE/run.sql"; psqlm "-At -f $STAGE/run.sql" | grep -v -e '^SET$' || true; }
mk() { # mk <file> <zones in scope> <sql> [settings for the transaction: a name switches it off, name=value sets it]
  { printf 'BEGIN;\nSET LOCAL ROLE m16_module;\n'
    printf "SELECT set_config('app.zones', (SELECT zones FROM m16.scope_set WHERE n = %s), true);\n" "$2"
    for s in ${4:-}; do case $s in *=*) printf 'SET LOCAL %s;\n' "${s/=/ = }" ;; *) printf 'SET LOCAL %s = off;\n' "$s" ;; esac; done
    printf '%s\nCOMMIT;\n' "$3"; } > "gen/$1.sql"
}
cell() { bench "gen/$1.sql" 1 "${SECS:-3}" | sed 's/.* tps, //; s/ ms//'; }
row() { # row <label> <sql> [settings]: one cell for each scope
  local out="" n
  for n in 1 20 100 1000; do mk "d28-cell" "$n" "$2" "${3:-}"; SECS=1 cell d28-cell >/dev/null; out="$out $(printf '%9s' "$(cell d28-cell)")"; done
  printf '%-62s%s\n' "$1" "$out"
}
head4() { printf '%-62s %9s %9s %9s %9s\n' "$1 (ms per transaction)" "1 zone" "20" "100" "1,000"; }
scope() { echo "BEGIN; SET LOCAL ROLE m16_module; SELECT set_config('app.zones', (SELECT zones FROM m16.scope_set WHERE n = $1), true) IS NOT NULL;"; }
plan() { # plan <zones> <sql>: the scans the planner picked, on one line
  sql "$(scope "$1") EXPLAIN (COSTS OFF) $2 ROLLBACK;" 2>&1 | grep -E 'Scan|Sort|Merge|Nested|Hash' | sed 's/^ *//; s/^-> *//' | head -5 | paste -sd'|' | sed 's/|/ | /g'
}
COLS="f.id, f.asset_id, f.zone_id, f.weakness_id, f.port, f.protocol, f.component, f.path, f.state, f.severity_rank, f.severity_source, f.is_authenticated, f.source_count, f.first_seen_at, f.opened_at, f.last_seen_at"
ORD="f.severity_rank, f.first_seen_at, f.id"
KORD="k.severity_rank, k.first_seen_at, k.id"
ZONES="unnest(string_to_array(current_setting('app.zones', true), ',')::uuid[]) z(id)"
INSCOPE="string_to_array(current_setting('app.zones', true), ',')::uuid[]"
# A: the asset is joined when the list is read. $1 = the criticalities, $2 = the column of the asset
a_plain()  { echo "SELECT $COLS FROM m16.finding_detail f JOIN m16.asset_crit a ON a.id = f.asset_id WHERE f.state = 'open' AND a.${2:-criticality_rank} = ANY ('{$1}') ORDER BY $ORD LIMIT 51;"; }
a_probe()  { echo "SELECT f.* FROM $ZONES CROSS JOIN LATERAL (SELECT $COLS FROM m16.finding_detail f WHERE f.zone_id = z.id AND f.state = 'open' AND EXISTS (SELECT 1 FROM m16.asset_crit a WHERE a.id = f.asset_id AND a.${2:-criticality_rank} = ANY ('{$1}')) ORDER BY $ORD LIMIT 51) f ORDER BY $ORD LIMIT 51;"; }
a_assets() { echo "WITH a AS MATERIALIZED (SELECT a.id FROM m16.asset_crit a WHERE a.zone_id = ANY ($INSCOPE) AND a.${2:-criticality_rank} = ANY ('{$1}')) SELECT f.* FROM a CROSS JOIN LATERAL (SELECT $COLS FROM m16.finding_detail f WHERE f.asset_id = a.id AND f.state = 'open' OFFSET 0) f ORDER BY $ORD LIMIT 51;"; }
a_walk()   { echo "SELECT $COLS FROM m16.finding_detail f WHERE f.state = 'open' AND EXISTS (SELECT 1 FROM m16.asset_crit a WHERE a.id = f.asset_id AND a.${2:-criticality_rank} = ANY ('{$1}')) ORDER BY $ORD LIMIT 51;"; }
# B: the copy on the finding. Zone by zone and criticality by criticality from the index, then the 51 rows that won
b_zone()   { echo "SELECT $COLS FROM (SELECT k.id FROM $ZONES CROSS JOIN unnest('{$1}'::smallint[]) c(r) CROSS JOIN LATERAL (SELECT k.severity_rank, k.first_seen_at, k.id FROM m16.finding_crit k WHERE k.zone_id = z.id AND k.state = 'open' AND k.asset_criticality_rank = c.r ORDER BY $KORD LIMIT 51) k ORDER BY $KORD LIMIT 51) top JOIN m16.finding_detail f ON f.id = top.id ORDER BY $ORD;"; }
b_walk()   { echo "SELECT $COLS FROM (SELECT k.id FROM unnest('{$1}'::smallint[]) c(r) CROSS JOIN LATERAL (SELECT k.severity_rank, k.first_seen_at, k.id FROM m16.finding_crit k WHERE k.state = 'open' AND k.asset_criticality_rank = c.r ORDER BY $KORD LIMIT 51) k ORDER BY $KORD LIMIT 51) top JOIN m16.finding_detail f ON f.id = top.id ORDER BY $ORD;"; }
a_count()  { echo "SELECT count(*) FROM m16.finding_detail f JOIN m16.asset_crit a ON a.id = f.asset_id WHERE f.state = 'open' AND a.${2:-criticality_rank} = ANY ('{$1}');"; }
a_count3() { echo "WITH a AS MATERIALIZED (SELECT a.id FROM m16.asset_crit a WHERE a.zone_id = ANY ($INSCOPE) AND a.criticality_rank = ANY ('{$1}')) SELECT count(*) FROM a JOIN m16.finding_detail f ON f.asset_id = a.id AND f.state = 'open';"; }
a_upto()   { echo "SELECT count(*) FROM (SELECT 1 FROM m16.finding_detail f JOIN m16.asset_crit a ON a.id = f.asset_id WHERE f.state = 'open' AND a.${2:-criticality_rank} = ANY ('{$1}') LIMIT 10001) s;"; }
b_count()  { echo "SELECT count(*) FROM m16.finding_crit k WHERE k.state = 'open' AND k.asset_criticality_rank = ANY ('{$1}');"; }
b_upto()   { echo "SELECT count(*) FROM (SELECT 1 FROM m16.finding_crit k WHERE k.state = 'open' AND k.asset_criticality_rank = ANY ('{$1}') LIMIT 10001) s;"; }
NOPAR="max_parallel_workers_per_gather=0"
WALK="enable_bitmapscan enable_sort max_parallel_workers_per_gather=0"
LOOP="enable_hashjoin enable_mergejoin enable_material enable_bitmapscan max_parallel_workers_per_gather=0"

if part 0; then
echo "== 0. size"
echo "assets by criticality (1 the most critical, 5 not rated): $(one "SELECT string_agg(criticality_rank || ': ' || c, ', ' ORDER BY criticality_rank) FROM (SELECT criticality_rank, count(*) c FROM m16.asset_crit GROUP BY 1) t")"
echo "open findings by the criticality of the asset: $(one "SELECT string_agg(r || ': ' || c, ', ' ORDER BY r) FROM (SELECT asset_criticality_rank r, count(*) c FROM m16.finding_crit WHERE state = 'open' GROUP BY 1) t")"
echo "zones without a critical asset: $(one "SELECT count(*) FROM m16.zone z WHERE NOT EXISTS (SELECT 1 FROM m16.asset_crit a WHERE a.zone_id = z.id AND a.criticality_rank = 1)") of $(one "SELECT count(*) FROM m16.zone")"
echo "sitting together: $(one "SELECT count(*) FROM m16.asset_crit WHERE clustered_rank = 1") critical assets in $(one "SELECT count(DISTINCT zone_id) FROM m16.asset_crit WHERE clustered_rank = 1") zones, with $(one "SELECT count(*) FROM m16.finding_detail f JOIN m16.asset_crit a ON a.id = f.asset_id WHERE f.state = 'open' AND a.clustered_rank = 1") open findings; zones with one in the scopes of 1, 20, 100, 1,000: $(one "SELECT string_agg(c::text, ', ' ORDER BY n) FROM (SELECT s.n, count(*) FILTER (WHERE EXISTS (SELECT 1 FROM m16.asset_crit a WHERE a.zone_id = z.id AND a.clustered_rank = 1)) c FROM m16.scope_set s JOIN m16.zone z ON z.id::text = ANY (string_to_array(s.zones, ',')) WHERE s.n > 0 GROUP BY 1) t")"
echo "the copy: $(one "SELECT pg_size_pretty(pg_table_size('m16.finding_crit')) || ' table; the two indexes that start with the criticality ' || pg_size_pretty(pg_relation_size('m16.finding_crit_zone')) || ' and ' || pg_size_pretty(pg_relation_size('m16.finding_crit_all'))")"
fi

for set in "1" "1,2" "3"; do
if part 1; then
echo "== 1. a page of the open findings on assets of criticality {$set}, most severe first: the asset joined at reading"
head4 "criticality {$set}"
row "A1 as the planner likes" "$(a_plain "$set")"
row "A2 zone by zone in order, asking for each finding's asset" "$(a_probe "$set")" "$NOPAR"
row "A3 starting from the assets" "$(a_assets "$set")" "$LOOP"
row "A4 in the order of the list, asking for each finding's asset" "$(a_walk "$set")" "$WALK"
for n in 1 100 1000; do echo "   A1, $n zones: $(plan "$n" "$(a_plain "$set")")"; done
fi
if part 2; then
echo "== 2. the same page from the copy on the finding"
head4 "criticality {$set}"
row "B1 zone by zone, criticality by criticality" "$(b_zone "$set")" "$NOPAR"
row "B2 criticality by criticality in the order of the list" "$(b_walk "$set")" "$WALK"
fi
done

if part 3; then
echo "== 3. the critical assets sit together in one zone out of twenty: a page of the findings on them"
head4 "criticality {1}, sitting together"
row "A1 as the planner likes" "$(a_plain 1 clustered_rank)"
row "A2 zone by zone in order, asking for each finding's asset" "$(a_probe 1 clustered_rank)" "$NOPAR"
row "A3 starting from the assets" "$(a_assets 1 clustered_rank)" "$LOOP"
row "A4 in the order of the list, asking for each finding's asset" "$(a_walk 1 clustered_rank)" "$WALK"
for n in 1 100 1000; do echo "   A1, $n zones: $(plan "$n" "$(a_plain 1 clustered_rank)")"; done
echo "(the copy answers a zone without such an asset from an empty range of the index: the cells of 1 and 20 zones in part 2 are its upper bound)"
fi

if part 4; then
echo "== 4. how many open findings on assets of a criticality"
for set in "1" "1,2" "3"; do
head4 "criticality {$set}"
row "A to the end, as the planner likes" "$(a_count "$set")" "$NOPAR"
row "A to the end, starting from the assets" "$(a_count3 "$set")" "$LOOP"
row "A up to 10,001" "$(a_upto "$set")" "$NOPAR"
row "B to the end" "$(b_count "$set")" "$NOPAR"
row "B up to 10,001" "$(b_upto "$set")" "$NOPAR"
done
fi

if part 5; then
echo "== 5. the open findings counted by the criticality of the asset (five groups)"
head4 "group by"
row "A joining the asset" "SELECT a.criticality_rank, count(*) FROM m16.finding_detail f JOIN m16.asset_crit a ON a.id = f.asset_id WHERE f.state = 'open' GROUP BY 1;" "$NOPAR"
row "B from the copy" "SELECT k.asset_criticality_rank, count(*) FROM m16.finding_crit k WHERE k.state = 'open' GROUP BY 1;" "$NOPAR"
fi

if part 7; then
echo "== 7. the open findings ordered by the criticality of the asset first, then as the list is"
CORD="k.asset_criticality_rank, k.severity_rank, k.first_seen_at, k.id"
head4 "a page in that order"
row "A as the planner likes" "SELECT $COLS FROM m16.finding_detail f JOIN m16.asset_crit a ON a.id = f.asset_id WHERE f.state = 'open' ORDER BY a.criticality_rank, $ORD LIMIT 51;" "$NOPAR"
row "B1 zone by zone" "SELECT $COLS FROM (SELECT k.r, k.id FROM $ZONES CROSS JOIN LATERAL (SELECT k.asset_criticality_rank AS r, k.severity_rank, k.first_seen_at, k.id FROM m16.finding_crit k WHERE k.zone_id = z.id AND k.state = 'open' ORDER BY $CORD LIMIT 51) k ORDER BY k.r, $KORD LIMIT 51) top JOIN m16.finding_detail f ON f.id = top.id ORDER BY top.r, $ORD;" "$NOPAR"
row "B2 in the order of the index" "SELECT $COLS FROM (SELECT k.asset_criticality_rank AS r, k.id FROM m16.finding_crit k WHERE k.state = 'open' ORDER BY $CORD LIMIT 51) top JOIN m16.finding_detail f ON f.id = top.id ORDER BY top.r, $ORD;" "$WALK"
fi

if part 8; then
echo "== 8. with a second condition: the findings of critical severity on assets of a criticality"
sev() { sed "s/f\.state = 'open'/f.state = 'open' AND f.severity_rank = 1/g; s/k\.state = 'open'/k.state = 'open' AND k.severity_rank = 1/g"; }
echo "open findings of critical severity: $(one "SELECT count(*) FROM m16.finding_crit WHERE state = 'open' AND severity_rank = 1"); of them on assets of criticality 1: $(one "SELECT count(*) FROM m16.finding_crit WHERE state = 'open' AND severity_rank = 1 AND asset_criticality_rank = 1"), of criticality 1 or 2: $(one "SELECT count(*) FROM m16.finding_crit WHERE state = 'open' AND severity_rank = 1 AND asset_criticality_rank <= 2")"
for set in "1" "1,2"; do
head4 "critical severity, criticality {$set}"
row "A2 zone by zone in order, asking for each finding's asset" "$(a_probe "$set" | sev)" "$NOPAR"
row "A3 starting from the assets" "$(a_assets "$set" | sev)" "$LOOP"
row "A4 in the order of the list, asking for each finding's asset" "$(a_walk "$set" | sev)" "$WALK"
row "B1 zone by zone, criticality by criticality" "$(b_zone "$set" | sev)" "$NOPAR"
row "B2 criticality by criticality in the order of the list" "$(b_walk "$set" | sev)" "$WALK"
done
fi

if part 9; then
echo "== 9. the newest first, from the copy: each criticality and each severity gives its newest page"
NEW="k.first_seen_at DESC, k.id DESC"
head4 "criticality {1,2}, newest first"
row "B1 zone by zone" "SELECT $COLS FROM (SELECT k.id FROM $ZONES CROSS JOIN unnest('{1,2}'::smallint[]) c(r) CROSS JOIN generate_series(1, 4) s(v) CROSS JOIN LATERAL (SELECT k.first_seen_at, k.id FROM m16.finding_crit k WHERE k.zone_id = z.id AND k.state = 'open' AND k.asset_criticality_rank = c.r AND k.severity_rank = s.v ORDER BY $NEW LIMIT 51) k ORDER BY $NEW LIMIT 51) top JOIN m16.finding_detail f ON f.id = top.id ORDER BY f.first_seen_at DESC, f.id DESC;" "$NOPAR"
row "B2 in the order of the index" "SELECT $COLS FROM (SELECT k.id FROM unnest('{1,2}'::smallint[]) c(r) CROSS JOIN generate_series(1, 4) s(v) CROSS JOIN LATERAL (SELECT k.first_seen_at, k.id FROM m16.finding_crit k WHERE k.state = 'open' AND k.asset_criticality_rank = c.r AND k.severity_rank = s.v ORDER BY $NEW LIMIT 51) k ORDER BY $NEW LIMIT 51) top JOIN m16.finding_detail f ON f.id = top.id ORDER BY f.first_seen_at DESC, f.id DESC;" "$WALK"
fi

if part 6; then
echo "== 6. keeping the copy: assets change criticality (each in one transaction, rolled back)"
{ printf 'SET client_min_messages = warning;\n'
  printf 'SELECT count(asset_criticality_rank) FROM m16.finding_crit WHERE asset_id = ANY (ARRAY(SELECT id FROM m16.asset WHERE n %% 30 = 0)) \\gset warm_\n'
  printf 'SELECT count(severity_rank) FROM m16.finding_detail WHERE asset_id = ANY (ARRAY(SELECT id FROM m16.asset WHERE n %% 30 = 0)) \\gset warm2_\n'
  step() { # step <label> <the statement, which ends in RETURNING 1>
    printf 'CHECKPOINT;\nBEGIN;\nSELECT clock_timestamp() AS t0, pg_current_wal_insert_lsn() AS l0 \\gset\n'
    printf 'WITH u AS (%s) SELECT count(*) AS n FROM u \\gset\n' "$2"
    printf "SELECT rpad('%s', 104) || lpad(:n::text, 8) || ' rows' || lpad(round(extract(epoch FROM clock_timestamp() - :'t0'::timestamptz) * 1000)::text, 8) || ' ms' || lpad(pg_size_pretty(pg_wal_lsn_diff(pg_current_wal_insert_lsn(), :'l0'::pg_lsn)), 10) || ' WAL';\nROLLBACK;\n" "$1"
  }
  for spec in "1,000 assets:n % 300 = 0" "10,000 assets:n % 30 = 0"; do
    label=${spec%%:*}; pick=${spec#*:}
    step "$label: the copy (a narrow table, four indexes)" "UPDATE m16.finding_crit k SET asset_criticality_rank = (k.asset_criticality_rank % 5 + 1)::smallint WHERE k.asset_id = ANY (ARRAY(SELECT id FROM m16.asset WHERE $pick)) RETURNING 1"
    step "$label: a column in an index of the findings (seven indexes)" "UPDATE m16.finding_detail f SET severity_rank = (f.severity_rank + 1)::smallint WHERE f.asset_id = ANY (ARRAY(SELECT id FROM m16.asset WHERE $pick)) RETURNING 1"
  done
  step "the first fill, 100,000 findings in the order of their identifiers: a column in no index of the findings" "UPDATE m16.finding_detail f SET updated_at = f.updated_at + interval '1 microsecond' WHERE f.id IN (SELECT id FROM m16.finding_detail ORDER BY id LIMIT 100000) RETURNING 1"
} > "$STAGE/d28-keep.sql"; chmod a+r "$STAGE/d28-keep.sql"
psqlm "-At -f $STAGE/d28-keep.sql" | grep -v -e '^SET$' -e '^BEGIN$' -e '^ROLLBACK$' -e '^CHECKPOINT$' -e '^$' || true
# one asset at a time, as the events of single assets arrive: 1,000 transactions, each rolled back
printf '\\set a random(0, 299999)\nBEGIN;\nUPDATE m16.finding_crit k SET asset_criticality_rank = (k.asset_criticality_rank %% 5 + 1)::smallint WHERE k.asset_id = (SELECT id FROM m16.asset WHERE n = :a);\nROLLBACK;\n' > gen/d28-cell.sql
printf '%-104s %s ms\n' "the copy, one asset at a time (rolled back)" "$(bench gen/d28-cell.sql 1 "${SECS:-3}" | sed 's/.* tps, //; s/ ms//')"
psqlm "-At -c \"VACUUM m16.finding_crit\" -c \"VACUUM m16.finding_detail\"" >/dev/null
echo "after: $(one "SELECT 'the copy differs from the assets on ' || count(*) || ' findings' FROM m16.finding_crit k JOIN m16.asset a ON a.id = k.asset_id WHERE k.asset_criticality_rank <> a.criticality_rank")"
fi
