#!/usr/bin/env bash
# D18 (FEAT-0030): the score of assets, on the data of D16 and D17 (run d17-rules.sh first: every open finding has its
# severity and every weakness its score). The score of an asset follows from its open findings (the highest score, two
# points for each other finding that is high or critical, up to ten), its criticality and whether its zone faces the
# internet. One row for each asset with an open finding (300,000 rows).
# What it costs: to work every asset out (first time, again with nothing changed, after the daily intelligence moved the
# scores of weaknesses), to work out 1,000 assets a worker took from its queue, the assets of the most common weakness
# when its score changes, and assets whose criticality changed; then the reads: the assets with the highest score in the
# scope of the caller, how many there are of each level, the scores of a page of assets, and the findings of one asset
# with their scores, which the explanation and "what if this finding were fixed" are worked out from when asked.
# One client, 3 s per cell, callers with 1, 20, 100 and 1,000 zones in scope. PARTS="3" runs only that part.
# Parts 1 and 2 write; each of their lines ran once.
set -euo pipefail
cd "$(dirname "$0")"; . ./lib.sh; mkdir -p gen
part() { case " ${PARTS:-0 1 2 3} " in *" $1 "*) return 0 ;; *) return 1 ;; esac; }
one() { psqlm "-At -c \"$1\""; }
sql() { # stops the script when the statement fails, so that no line is printed for work that was not done
  local out; printf 'SET client_min_messages = warning;\n%s\n' "$1" > "$STAGE/run.sql"; chmod a+r "$STAGE/run.sql"
  out=$(psqlm "-At -f $STAGE/run.sql") || { echo "a statement failed: see the error above" >&2; exit 1; }
  printf '%s\n' "$out" | grep -v -e '^SET$' -e '^DO$' -e '^COMMIT$' -e '^BEGIN$' -e '^$' || true
}
lsn() { one "SELECT pg_current_wal_lsn()"; }
timed() { # timed <label> <sql>: one run, wall time and WAL written
  local a b t0 t1; a=$(lsn); t0=$(date +%s.%N); sql "$2" >/dev/null; t1=$(date +%s.%N); b=$(lsn)
  printf '%-92s %8.0f ms %10s WAL\n' "$1" "$(echo "($t1 - $t0) * 1000" | bc -l)" "$(one "SELECT pg_size_pretty(pg_wal_lsn_diff('$b', '$a'))")"
}
[ "${SKIP_SETUP:-0}" = 1 ] || psqlf d18-setup.sql >/dev/null 2>&1

# The open findings of some assets, gathered by asset. The highest score and the severity of the finding that has it come
# out of one max(): the score is packed in front of the severity (score * 10 + 4 - rank).
AGG() { # AGG <condition on the finding c>
  echo "SELECT c.asset_id, count(*) AS open_count, count(*) FILTER (WHERE c.severity IN ('critical', 'high')) AS high_count,
               max(s.score * 10 + 4 - CASE c.severity WHEN 'critical' THEN 1 WHEN 'high' THEN 2 WHEN 'medium' THEN 3 ELSE 4 END) AS top
        FROM m16.core_finding c JOIN m16.asset a ON a.id = c.asset_id AND a.zone_id = c.zone_id
        JOIN m16.weakness_score s ON s.weakness_id = c.subject_id
        WHERE c.state = 'open' AND $1 GROUP BY c.asset_id"
}
# The same with the identifier of the finding that has the highest score, which needs the findings of each asset in order.
AGG_ID() {
  echo "SELECT c.asset_id, count(*) AS open_count, count(*) FILTER (WHERE c.severity IN ('critical', 'high')) AS high_count,
               max(s.score) AS top_score, (array_agg(c.id ORDER BY s.score DESC, c.id))[1] AS top_finding_id
        FROM m16.core_finding c JOIN m16.asset a ON a.id = c.asset_id AND a.zone_id = c.zone_id
        JOIN m16.weakness_score s ON s.weakness_id = c.subject_id
        WHERE c.state = 'open' AND $1 GROUP BY c.asset_id"
}
# The formula of the draft, written in SQL here (the implementation works it out in the engine): the highest score, plus
# two points for each other finding that is high or critical up to ten, capped at 100; times the factor of the
# criticality (1, 0.9, 0.75, 0.6; none counts as medium) and of the exposure (1 facing the internet, 0.85 inside).
STORE() { # STORE <condition on the finding c>
  echo "WITH g AS ($(AGG "$1")),
    calc AS (
      SELECT a.id AS asset_id, a.zone_id, g.open_count, g.high_count, (g.top / 10)::smallint AS top_score, (4 - g.top % 10)::smallint AS top_severity_rank,
             a.criticality_rank, z.exposure,
             LEAST(100, g.top / 10 + LEAST(10, 2 * (g.high_count - CASE WHEN 4 - g.top % 10 <= 2 THEN 1 ELSE 0 END)))::smallint AS base
      FROM g JOIN m16.asset a ON a.id = g.asset_id JOIN m16.zone z ON z.id = a.zone_id),
    fin AS (
      SELECT *, round(base * (ARRAY[1, 0.9, 0.75, 0.6, 0.75])[criticality_rank] * CASE exposure WHEN 'internet-facing' THEN 1 ELSE 0.85 END)::smallint AS score FROM calc)
    INSERT INTO m16.asset_score AS t (asset_id, zone_id, score, level_rank, base, top_score, top_severity_rank, high_count, open_count, criticality_rank, exposure, formula_number)
    SELECT asset_id, zone_id, score, CASE WHEN score >= 85 THEN 1 WHEN score >= 65 THEN 2 WHEN score >= 40 THEN 3 ELSE 4 END,
           base, top_score, top_severity_rank, high_count, open_count, criticality_rank, exposure, 1
    FROM fin
    ON CONFLICT (asset_id) DO UPDATE
      SET zone_id = EXCLUDED.zone_id, score = EXCLUDED.score, level_rank = EXCLUDED.level_rank, base = EXCLUDED.base, top_score = EXCLUDED.top_score,
          top_severity_rank = EXCLUDED.top_severity_rank, high_count = EXCLUDED.high_count, open_count = EXCLUDED.open_count,
          criticality_rank = EXCLUDED.criticality_rank, exposure = EXCLUDED.exposure, computed_at = now(), updated_at = now(), version = t.version + 1
      WHERE (t.zone_id, t.score, t.base, t.top_score, t.top_severity_rank, t.high_count, t.open_count, t.criticality_rank, t.exposure)
            IS DISTINCT FROM (EXCLUDED.zone_id, EXCLUDED.score, EXCLUDED.base, EXCLUDED.top_score, EXCLUDED.top_severity_rank, EXCLUDED.high_count, EXCLUDED.open_count, EXCLUDED.criticality_rank, EXCLUDED.exposure);"
}
# an asset that has no open finding any more has no score
GONE() { echo "DELETE FROM m16.asset_score t WHERE $1 AND NOT EXISTS (SELECT 1 FROM m16.core_finding c WHERE c.asset_id = t.asset_id AND c.zone_id = t.zone_id AND c.state = 'open');"; }
rewritten() { one "SELECT count(*) FROM m16.asset_score WHERE updated_at > '$1'"; }
now() { one "SELECT clock_timestamp()"; }
# the scores of the weaknesses, as d17-run.sh works them out
SCORES="WITH s AS (
    SELECT w.id, coalesce(w.cvss_base, (ARRAY[9.5, 8.0, 5.5, 2.0])[w.severity_rank]) * 6 AS rating_part,
           CASE WHEN w.known_exploited THEN 40 ELSE coalesce(w.epss_percentile, 0) * 25 + CASE WHEN w.exploit_available THEN 10 ELSE 0 END END AS exploitation_part,
           w.known_exploited, w.intel_updated_at
    FROM m16.weakness w),
  r AS (SELECT s.*, round(rating_part + exploitation_part)::smallint AS score FROM s)
  INSERT INTO m16.weakness_score AS t (weakness_id, score, severity_rank, factors, formula_number, intel_updated_at)
  SELECT id, score, LEAST(CASE WHEN score >= 85 THEN 1 WHEN score >= 65 THEN 2 WHEN score >= 40 THEN 3 ELSE 4 END, CASE WHEN known_exploited THEN 2 ELSE 4 END),
         jsonb_build_object('rating', round(rating_part, 1), 'exploitation', round(exploitation_part, 1), 'knownExploited', known_exploited), 1, intel_updated_at
  FROM r
  ON CONFLICT (weakness_id) DO UPDATE
    SET score = EXCLUDED.score, severity_rank = EXCLUDED.severity_rank, factors = EXCLUDED.factors, intel_updated_at = EXCLUDED.intel_updated_at,
        computed_at = now(), updated_at = now(), version = t.version + 1
    WHERE (t.score, t.severity_rank, t.factors) IS DISTINCT FROM (EXCLUDED.score, EXCLUDED.severity_rank, EXCLUDED.factors);"

if part 0; then
echo "== 0. the data"
echo "assets: $(one "SELECT count(*) FROM m16.asset"); with an open finding: $(one "SELECT count(DISTINCT asset_id) FROM m16.core_finding WHERE state = 'open'"); open findings: $(one "SELECT count(*) FROM m16.core_finding WHERE state = 'open'")"
echo "open findings of an asset: $(one "SELECT 'median ' || percentile_disc(0.5) WITHIN GROUP (ORDER BY c) || ', 99th percentile ' || percentile_disc(0.99) WITHIN GROUP (ORDER BY c) || ', most ' || max(c) FROM (SELECT count(*) c FROM m16.core_finding WHERE state = 'open' GROUP BY asset_id) t")"
echo "open findings by severity: $(one "SELECT string_agg(severity || ' ' || c, ', ' ORDER BY r) FROM (SELECT severity, count(*) c, CASE severity WHEN 'critical' THEN 1 WHEN 'high' THEN 2 WHEN 'medium' THEN 3 ELSE 4 END r FROM m16.core_finding WHERE state = 'open' GROUP BY 1) t")"
fi

if part 1; then
echo "== 1. every asset worked out"
timed "gathering the open findings by asset, without storing anything" "SELECT count(*), sum(open_count) FROM ($(AGG "true")) g;"
timed "the same, with the identifier of the finding that has the highest score" "SELECT count(*), sum(open_count) FROM ($(AGG_ID "true")) g;"
timed "worked out and stored for the first time, one statement" "$(STORE "true")"
echo "   rows: $(one "SELECT count(*) FROM m16.asset_score"), $(one "SELECT pg_size_pretty(pg_table_size('m16.asset_score')) || ' table, ' || pg_size_pretty(pg_indexes_size('m16.asset_score')) || ' indexes'")"
echo "   assets by level: $(one "SELECT string_agg(level_rank || ': ' || c, ', ' ORDER BY level_rank) FROM (SELECT level_rank, count(*) c FROM m16.asset_score GROUP BY 1) t")"
echo "   the level of the asset against the highest severity among its findings: $(one "SELECT string_agg(d || ': ' || c, ', ' ORDER BY d) FROM (SELECT CASE WHEN level_rank = top_severity_rank THEN 'same' WHEN level_rank > top_severity_rank THEN 'lower' ELSE 'higher' END d, count(*) c FROM m16.asset_score GROUP BY 1) t")"
sql "VACUUM (ANALYZE) m16.asset_score;" >/dev/null
timed "worked out again with nothing changed: no row written" "$(STORE "true") $(GONE "true")"
timed "the same in transactions of 20,000 assets" "DO \$\$ DECLARE lo int := 0; BEGIN WHILE lo < 300000 LOOP $(STORE "c.asset_id IN (SELECT id FROM m16.asset WHERE n >= lo AND n < lo + 20000)") COMMIT; lo := lo + 20000; END LOOP; END \$\$;"
t0=$(now)
sql "UPDATE m16.weakness SET epss_percentile = LEAST(1, epss_percentile + 0.05) WHERE n % 10 < 7;" >/dev/null
timed "the daily intelligence moved 70 % of the weaknesses: their scores worked out again" "$SCORES"
echo "   weaknesses whose score changed: $(one "SELECT count(*) FROM m16.weakness_score WHERE updated_at > '$t0'") of 20,000"
t0=$(now)
timed "every asset after that, one statement" "$(STORE "true")"
echo "   asset scores rewritten: $(rewritten "$t0") of $(one "SELECT count(*) FROM m16.asset_score")"
sql "VACUUM (ANALYZE) m16.asset_score;" >/dev/null
fi

if part 2; then
echo "== 2. some assets worked out"
BATCH="c.asset_id = ANY ((SELECT ids FROM m16.asset_pick WHERE b = i)::uuid[])"
timed "100 batches of 1,000 assets from the queue, a transaction each, nothing changed" "DO \$\$ BEGIN FOR i IN 0..99 LOOP $(STORE "$BATCH") $(GONE "t.asset_id = ANY ((SELECT ids FROM m16.asset_pick WHERE b = i)::uuid[])") COMMIT; END LOOP; END \$\$;"
sql "UPDATE m16.core_finding c SET state = 'resolved', resolved_at = now() FROM (SELECT DISTINCT ON (asset_id) id FROM m16.core_finding WHERE state = 'open' AND asset_id = ANY (ARRAY(SELECT unnest(ids) FROM m16.asset_pick WHERE b < 10)) ORDER BY asset_id, id) p WHERE c.id = p.id;" >/dev/null
t0=$(now)
timed "10 batches after one finding of each of their assets was resolved" "DO \$\$ BEGIN FOR i IN 0..9 LOOP $(STORE "$BATCH") $(GONE "t.asset_id = ANY ((SELECT ids FROM m16.asset_pick WHERE b = i)::uuid[])") COMMIT; END LOOP; END \$\$;"
echo "   asset scores rewritten: $(rewritten "$t0") of 10,000"
N0="(SELECT id FROM m16.weakness WHERE n = 0)"
OF_N0="c.asset_id IN (SELECT f.asset_id FROM m16.core_finding f WHERE f.subject_kind = 'weakness' AND f.subject_id = $N0 AND f.state = 'open')"
echo "   assets with an open finding of the most common weakness: $(one "SELECT count(DISTINCT asset_id) FROM m16.core_finding f WHERE f.subject_id = $N0 AND f.state = 'open'")"
sql "UPDATE m16.weakness_score SET score = CASE WHEN score > 50 THEN score - 30 ELSE score + 30 END WHERE weakness_id = $N0;" >/dev/null
t0=$(now)
timed "the score of the most common weakness changed: its assets, one statement" "$(STORE "$OF_N0")"
echo "   asset scores rewritten: $(rewritten "$t0")"
sql "UPDATE m16.weakness_score SET score = CASE WHEN score > 50 THEN score - 30 ELSE score + 30 END WHERE weakness_id = $N0;" >/dev/null
timed "the same, 10,000 assets a transaction" "DO \$\$ DECLARE lo int := 0; BEGIN WHILE lo < 300000 LOOP $(STORE "c.asset_id IN (SELECT a.id FROM m16.asset a WHERE a.n >= lo AND a.n < lo + 30000) AND $OF_N0") COMMIT; lo := lo + 30000; END LOOP; END \$\$;"
sql "UPDATE m16.asset SET criticality_rank = CASE criticality_rank WHEN 5 THEN 2 ELSE 5 END WHERE id = ANY (ARRAY(SELECT unnest(ids) FROM m16.asset_pick WHERE b BETWEEN 20 AND 24));" >/dev/null
t0=$(now)
timed "the criticality of 5,000 assets changed (a rule was edited): 5 batches" "DO \$\$ BEGIN FOR i IN 20..24 LOOP $(STORE "$BATCH") COMMIT; END LOOP; END \$\$;"
echo "   asset scores rewritten: $(rewritten "$t0") of 5,000"
sql "VACUUM (ANALYZE) m16.asset_score; VACUUM (ANALYZE) m16.core_finding;" >/dev/null
fi

if part 3; then
echo "== 3. reading"
mk() { # mk <file> <zones in scope> <sql> [settings]
  { printf '\\set b random(0, 99)\nBEGIN;\nSET LOCAL ROLE m16_module;\n'
    printf "SELECT set_config('app.zones', (SELECT zones FROM m16.scope_set WHERE n = %s), true);\n" "$2"
    for s in ${4:-}; do case $s in *=*) printf 'SET LOCAL %s;\n' "${s/=/ = }" ;; *) printf 'SET LOCAL %s = off;\n' "$s" ;; esac; done
    printf '%s\nCOMMIT;\n' "$3"; } > "gen/$1.sql"
}
cell() { bench "gen/$1.sql" 1 "${SECS:-3}" | sed 's/.* tps, //; s/ ms//'; }
row() { local out="" n; for n in 1 20 100 1000; do mk "d18-cell" "$n" "$2" "${3:-}"; out="$out $(printf '%9s' "$(cell d18-cell)")"; done; printf '%-66s%s\n' "$1" "$out"; }
head4() { printf '%-66s %9s %9s %9s %9s\n' "$1 (ms per transaction)" "1 zone" "20" "100" "1,000"; }
scope() { echo "BEGIN; SET LOCAL ROLE m16_module; SELECT set_config('app.zones', (SELECT zones FROM m16.scope_set WHERE n = $1), true) IS NOT NULL;"; }
echo "assets with a score a caller sees: $(for n in 1 20 100 1000; do printf '%s zones: %s; ' "$n" "$(sql "$(scope "$n") SELECT count(*) FROM m16.asset_score; ROLLBACK;" | tail -1)"; done)"
COLS="t.asset_id, t.zone_id, t.score, t.level_rank, t.top_score, t.high_count, t.open_count, t.criticality_rank, t.exposure, t.computed_at"
ORD="t.score DESC, t.asset_id"
ZONES="unnest(string_to_array(current_setting('app.zones', true), ',')::uuid[]) z(id)"
WALK="enable_bitmapscan enable_sort max_parallel_workers_per_gather=0"
plain()     { echo "SELECT $COLS FROM m16.asset_score t WHERE true ${1:-} ORDER BY $ORD LIMIT 51;"; }
keysfirst() { echo "SELECT $COLS FROM (SELECT k.asset_id FROM $ZONES CROSS JOIN LATERAL (SELECT t.score, t.asset_id FROM m16.asset_score t WHERE t.zone_id = z.id ${1:-} ORDER BY $ORD LIMIT 51) k ORDER BY k.score DESC, k.asset_id LIMIT 51) top JOIN m16.asset_score t ON t.asset_id = top.asset_id ORDER BY $ORD;"; }
head4 "the 50 assets with the highest score"
row "  as written, the planner chooses" "$(plain)"
row "  as written, walking the index that gives the order" "$(plain)" "$WALK"
row "  the top of each zone, keys first, then the 51 rows" "$(keysfirst)"
head4 "the same, only assets of critical or high criticality"
row "  as written, walking the index that gives the order" "$(plain "AND t.criticality_rank <= 2")" "$WALK"
row "  the top of each zone, keys first" "$(keysfirst "AND t.criticality_rank <= 2")"
head4 "counting"
row "  how many assets of each level" "SELECT t.level_rank, count(*) FROM m16.asset_score t GROUP BY 1;"
row "  critical and high, by zone" "SELECT t.zone_id, count(*) FROM m16.asset_score t WHERE t.level_rank <= 2 GROUP BY 1 ORDER BY 2 DESC LIMIT 20;"
row "  the total to 10,001" "SELECT count(*) FROM (SELECT 1 FROM m16.asset_score t LIMIT 10001) s;"
head4 "by identifier"
row "  the scores of 50 assets of a page" "SELECT $COLS FROM unnest((SELECT ids[1:50] FROM m16.asset_pick WHERE b = :b)) i(id) JOIN m16.asset_score t ON t.asset_id = i.id;"
row "  the scores of 100 assets" "SELECT $COLS FROM unnest((SELECT ids[1:100] FROM m16.asset_pick WHERE b = :b)) i(id) JOIN m16.asset_score t ON t.asset_id = i.id;"
BIG=$(one "SELECT asset_id FROM m16.core_finding WHERE state = 'open' GROUP BY 1 ORDER BY count(*) DESC LIMIT 1")
FINDINGS="SELECT c.id, c.kind, c.severity, c.reported_severity, s.score FROM m16.core_finding c JOIN m16.weakness_score s ON s.weakness_id = c.subject_id WHERE c.state = 'open' AND c.asset_id ="
head4 "the open findings of one asset with their scores, highest first"
row "  an asset of a page (8 findings on average)" "$FINDINGS (SELECT ids[1] FROM m16.asset_pick WHERE b = :b) ORDER BY s.score DESC, c.id;"
echo "  the asset with the most open findings ($(one "SELECT count(*) FROM m16.core_finding WHERE state = 'open' AND asset_id = '$BIG'")), no scope set: $(mk d18-big 1000 "$FINDINGS '$BIG' ORDER BY s.score DESC, c.id;"; cell d18-big) ms"
fi
