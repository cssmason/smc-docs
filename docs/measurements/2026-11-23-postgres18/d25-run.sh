#!/usr/bin/env bash
# D25 (FEAT-0036): what each fix would lower on each asset, kept beside the score of the asset (run d24-run.sh first).
# Asked: D24 worked the ranking "which fix lowers the scores of a scope the most" out at each read, which holds up to
# some 50,000 findings. What if the number is kept for each asset and each of its fixes when the asset is worked out:
# how big is that, how long does the ranking of a scope take when it is added up from the kept rows, and what does
# keeping them cost beside working out the score of the asset.
# Reads: one client, 3 seconds a cell, as the role of a module under the row policy. Writes: each line ran once.
# PARTS="1" runs only that part; SKIP_SETUP=1 keeps the tables of the last run.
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
timed() { # timed <label> <sql>: one run, wall time, WAL written, and what the statement answered
  local a b t0 t1 out; sql "CHECKPOINT;" >/dev/null; a=$(lsn); t0=$(date +%s.%N); out=$(sql "$2" | tail -1); t1=$(date +%s.%N); b=$(lsn)
  printf '%-86s %8.0f ms %10s WAL  %s\n' "$1" "$(echo "($t1 - $t0) * 1000" | bc -l)" "$(one "SELECT pg_size_pretty(pg_wal_lsn_diff('$b', '$a'))")" "$out"
}
mk() { # mk <zones in scope> <sql>: a transaction as a module with that scope
  { printf 'BEGIN;\nSET LOCAL ROLE m16_module;\n'
    printf "SELECT set_config('app.zones', (SELECT zones FROM m16.scope_set WHERE n = %s), true);\n" "$1"
    printf '%s\nCOMMIT;\n' "$2"; } > gen/d25-cell.sql
}
cell() { bench gen/d25-cell.sql 1 "${SECS:-3}" | sed 's/.* tps, //; s/ ms//'; }
row() { local out="" n; for n in 0 1 20 100 1000; do mk "$n" "$2"; out="$out $(printf '%9s' "$(cell)")"; done; printf '%-78s%s\n' "$1" "$out"; }
head4() { printf '%-78s %9s %9s %9s %9s %9s\n' "$1 (ms per transaction)" "small" "1 zone" "20" "100" "1,000"; }
facts() { # facts <label> <sql giving one value>: the value in each of the five scopes
  local out="" n; for n in 0 1 20 100 1000; do
    { printf 'SET ROLE m16_module;\n'; printf "SELECT set_config('app.zones', (SELECT zones FROM m16.scope_set WHERE n = %s), false);\n" "$n"; printf '%s\n' "$2"; } > "$STAGE/fact.sql"; chmod a+r "$STAGE/fact.sql"
    out="$out $(printf '%9s' "$(psqlm "-At -f $STAGE/fact.sql" | tail -1)")"; done
  printf '%-78s%s\n' "$1" "$out"
}
[ "${SKIP_SETUP:-0}" = 1 ] || psqlf d25-setup.sql >/dev/null

RANK() { echo "CASE $1 WHEN 'critical' THEN 1 WHEN 'high' THEN 2 WHEN 'medium' THEN 3 ELSE 4 END"; }
# what a finding counts as in the score of its asset, as in D19 and D24
COUNTED_SCORE="CASE WHEN c.score_effect = 'residual' THEN LEAST(s.score, CASE c.residual_risk WHEN 'high' THEN 70 WHEN 'medium' THEN 45 ELSE 20 END) ELSE s.score END"
COUNTED_RANK="CASE WHEN c.score_effect = 'residual' THEN GREATEST($(RANK c.severity), CASE c.residual_risk WHEN 'high' THEN 2 WHEN 'medium' THEN 3 ELSE 4 END) ELSE $(RANK c.severity) END"
COUNTS="(c.score_effect IS NULL OR c.score_effect <> 'excluded')"
BASE() { echo "LEAST(100, ($1) / 10 + LEAST(10, 2 * (($2) - CASE WHEN 4 - ($1) % 10 <= 2 THEN 1 ELSE 0 END)))"; }
COEF="(ARRAY[1, 0.9, 0.75, 0.6, 0.75])[a.criticality_rank] * CASE a.exposure WHEN 'internet-facing' THEN 1 ELSE 0.85 END"
# the open findings that count, each with its fix (or none): of every asset, or of the assets picked
FB="SELECT c.asset_id, c.fix_id, ($COUNTED_SCORE) AS sc, ($COUNTED_RANK) AS rk
    FROM m16.finding_brief c JOIN m16.weakness_score s ON s.weakness_id = c.subject_id
    WHERE $COUNTS"
FB_PICK() { echo "SELECT c.asset_id, c.fix_id, ($COUNTED_SCORE) AS sc, ($COUNTED_RANK) AS rk
    FROM m16.asset_pick p JOIN m16.finding_brief c ON c.zone_id = p.zone_id AND c.asset_id = p.asset_id
    JOIN m16.weakness_score s ON s.weakness_id = c.subject_id
    WHERE p.n <= $1 AND $COUNTS"; }
# each asset with each of its fixes: what the asset scores now and what it would score without the findings of the fix
CALC() { # CALC <findings>
  echo "WITH f AS ($1),
  g AS (SELECT asset_id, fix_id, count(*) AS n, count(*) FILTER (WHERE rk <= 2) AS hi, max(sc * 10 + 4 - rk) AS top FROM f GROUP BY asset_id, fix_id),
  r AS (SELECT g.*, sum(n) OVER w AS n_all, sum(hi) OVER w AS hi_all, max(top) OVER w AS top_all,
               row_number() OVER (PARTITION BY asset_id ORDER BY top DESC, fix_id) AS pos,
               nth_value(top, 2) OVER (PARTITION BY asset_id ORDER BY top DESC, fix_id ROWS BETWEEN UNBOUNDED PRECEDING AND UNBOUNDED FOLLOWING) AS top_2nd
        FROM g WINDOW w AS (PARTITION BY asset_id)),
  calc AS (SELECT r.fix_id, r.asset_id, a.zone_id, r.n, a.criticality_rank,
                  round($(BASE r.top_all r.hi_all) * $COEF) AS now,
                  CASE WHEN r.n_all = r.n THEN 0
                       ELSE round($(BASE "CASE WHEN r.pos = 1 THEN r.top_2nd ELSE r.top_all END" "r.hi_all - r.hi") * $COEF) END AS then_
           FROM r JOIN m16.asset_score a ON a.asset_id = r.asset_id WHERE r.fix_id IS NOT NULL)"
}
RANKING="SELECT fix_id, sum(n) AS findings, count(*) AS assets, count(*) FILTER (WHERE criticality_rank = 1) AS critical_assets,
         sum(now - then_) AS lowered, count(*) FILTER (WHERE now > then_) AS assets_lowered FROM calc GROUP BY fix_id"
KEPT="SELECT fix_id, sum(finding_count) AS findings, count(*) AS assets, count(*) FILTER (WHERE criticality_rank = 1) AS critical_assets,
      sum(lowered) AS lowered, count(*) FILTER (WHERE lowered > 0) AS assets_lowered FROM m16.asset_fix_impact GROUP BY fix_id"
# What the picked assets should have, written where it differs from what is kept and removed where a fix is gone.
# The rows are compared before the write: ON CONFLICT DO UPDATE locks every row it meets, also when its own WHERE
# then says there is nothing to change, and a lock is a write (the first try of this script paid 8.5 MB of WAL for
# 1,000 assets with nothing to change).
KEEP() { # KEEP <how many assets>
  echo "$(CALC "$(FB_PICK "$1")"),
  gone AS (DELETE FROM m16.asset_fix_impact k USING m16.asset_pick p
           WHERE p.n <= $1 AND k.asset_id = p.asset_id AND NOT EXISTS (SELECT 1 FROM calc n WHERE n.asset_id = k.asset_id AND n.fix_id = k.fix_id) RETURNING 1),
  put AS (INSERT INTO m16.asset_fix_impact AS k (asset_id, fix_id, zone_id, finding_count, lowered, criticality_rank)
          SELECT n.asset_id, n.fix_id, n.zone_id, n.n, n.now - n.then_, n.criticality_rank
          FROM calc n LEFT JOIN m16.asset_fix_impact o ON o.asset_id = n.asset_id AND o.fix_id = n.fix_id
          WHERE o.asset_id IS NULL
             OR (o.zone_id, o.finding_count, o.lowered, o.criticality_rank) IS DISTINCT FROM (n.zone_id, n.n::int, (n.now - n.then_)::smallint, n.criticality_rank)
          ON CONFLICT (asset_id, fix_id) DO UPDATE SET zone_id = EXCLUDED.zone_id, finding_count = EXCLUDED.finding_count,
            lowered = EXCLUDED.lowered, criticality_rank = EXCLUDED.criticality_rank
          RETURNING 1)
  SELECT 'written ' || (SELECT count(*) FROM put) || ', removed ' || (SELECT count(*) FROM gone);"
}

if part 0; then
echo "== 0. keeping what each fix lowers on each asset: one row for an asset and a fix"
if [ "${SKIP_SETUP:-0}" != 1 ]; then
timed "working it out for every asset and writing the rows" "SET ROLE m16_owner; INSERT INTO m16.asset_fix_impact $(CALC "$FB") SELECT asset_id, fix_id, zone_id, n, now - then_, criticality_rank FROM calc; SELECT 'rows ' || count(*) FROM m16.asset_fix_impact;"
timed "the index by zone and fix" "SET ROLE m16_owner;
  CREATE INDEX asset_fix_impact_zone ON m16.asset_fix_impact (zone_id, fix_id) INCLUDE (lowered, finding_count, criticality_rank);
  SELECT 'made';"
sql "VACUUM (ANALYZE) m16.asset_fix_impact;"
fi
echo "rows $(one "SELECT count(*) FROM m16.asset_fix_impact") for $(one "SELECT count(DISTINCT asset_id) FROM m16.asset_fix_impact") assets and $(one "SELECT count(DISTINCT fix_id) FROM m16.asset_fix_impact") fixes; of them $(one "SELECT count(*) FROM m16.asset_fix_impact WHERE lowered > 0") lower a score"
echo "fixes on one asset: $(one "SELECT 'the middle one ' || (percentile_disc(0.5) WITHIN GROUP (ORDER BY c)) || ', nine in ten at most ' || (percentile_disc(0.9) WITHIN GROUP (ORDER BY c)) || ', the most ' || max(c) FROM (SELECT count(*) c FROM m16.asset_fix_impact GROUP BY asset_id) t")"
echo "the table $(one "SELECT pg_size_pretty(pg_relation_size('m16.asset_fix_impact'))"), its key $(one "SELECT pg_size_pretty(pg_relation_size('m16.asset_fix_impact_pkey'))"), the index by zone and fix $(one "SELECT pg_size_pretty(pg_relation_size('m16.asset_fix_impact_zone'))")"
facts "rows in the scope" "SELECT count(*) FROM m16.asset_fix_impact;"
fi

FMAX=$(one "SELECT fix_id FROM m16.finding_fix GROUP BY fix_id ORDER BY count(*) DESC, fix_id LIMIT 1")
FMID=$(one "SELECT fix_id FROM (SELECT fix_id, count(*) c FROM m16.finding_fix GROUP BY fix_id) t ORDER BY abs(c - (SELECT percentile_disc(0.5) WITHIN GROUP (ORDER BY c2) FROM (SELECT count(*) c2 FROM m16.finding_fix GROUP BY fix_id) u)), fix_id LIMIT 1")

if part 1; then
echo "== 1. the ranking of a scope: the 51 fixes that lower the most"
head4 "added up from the kept rows"
row "the 51 that lower the most" "$KEPT ORDER BY lowered DESC, fix_id LIMIT 51;"
row "the same, with how many fixes there are in all" "SELECT t.*, count(*) OVER () AS fixes FROM ($KEPT) t ORDER BY lowered DESC, fix_id LIMIT 51;"
row "the 51 on the most assets" "$KEPT ORDER BY assets DESC, fix_id LIMIT 51;"
row "a later page: the 51 after a given fix" "WITH t AS ($KEPT) SELECT * FROM t WHERE lowered < 20 OR (lowered = 20 AND fix_id > '$FMID') ORDER BY lowered DESC, fix_id LIMIT 51;"
ONE() { echo "SELECT sum(finding_count), count(*), count(*) FILTER (WHERE criticality_rank = 1), sum(lowered) FROM m16.asset_fix_impact WHERE fix_id = '$1';"; }
head4 "one fix: what it lowers in the scope, with the index by zone and fix alone"
row "the fix with the most findings" "$(ONE "$FMAX")"
row "a fix with the middle number of findings" "$(ONE "$FMID")"
timed "a second index, by fix and zone" "SET ROLE m16_owner; CREATE INDEX asset_fix_impact_fix ON m16.asset_fix_impact (fix_id, zone_id) INCLUDE (lowered, finding_count, criticality_rank); ANALYZE m16.asset_fix_impact; SELECT pg_size_pretty(pg_relation_size('m16.asset_fix_impact_fix'));"
head4 "one fix, with the second index"
row "the fix with the most findings" "$(ONE "$FMAX")"
row "a fix with the middle number of findings" "$(ONE "$FMID")"
sql "SET ROLE m16_owner; DROP INDEX m16.asset_fix_impact_fix;" >/dev/null
head4 "for comparison, the same day: worked out at the read as in D24 (b)"
row "the 51 that lower the most" "$(CALC "$FB") $RANKING ORDER BY lowered DESC, fix_id LIMIT 51;"
fi

if part 2; then
echo "== 2. the kept rows against the ranking worked out at the read"
{ printf 'SET ROLE m16_module;\n'; printf "SELECT set_config('app.zones', (SELECT zones FROM m16.scope_set WHERE n = 20), false);\n"
  printf 'CREATE TEMP TABLE worked AS %s %s;\n' "$(CALC "$FB")" "$RANKING"
  printf 'CREATE TEMP TABLE kept AS %s;\n' "$KEPT"
  printf '%s\n' "SELECT 'in the scope of 20 zones: fixes ' || (SELECT count(*) FROM kept) || '; the two give the same rows: ' || (NOT EXISTS (SELECT * FROM kept EXCEPT SELECT * FROM worked) AND NOT EXISTS (SELECT * FROM worked EXCEPT SELECT * FROM kept)) || '; the best lowers ' || (SELECT max(lowered) FROM kept);"
} > "$STAGE/fact.sql"; chmod a+r "$STAGE/fact.sql"
psqlm "-At -f $STAGE/fact.sql" | grep -v -e '^SET$' -e '^SELECT' -e ',01a' -e '^[0-9a-f-]*$' | sed 's/^/     /'
{ printf 'SET ROLE m16_module;\n'; printf "SELECT set_config('app.zones', (SELECT zones FROM m16.scope_set WHERE n = 1000), false);\n"
  printf 'CREATE TEMP TABLE worked AS %s %s;\n' "$(CALC "$FB")" "$RANKING"
  printf 'CREATE TEMP TABLE kept AS %s;\n' "$KEPT"
  printf '%s\n' "SELECT 'in every zone: fixes ' || (SELECT count(*) FROM kept) || '; the two give the same rows: ' || (NOT EXISTS (SELECT * FROM kept EXCEPT SELECT * FROM worked) AND NOT EXISTS (SELECT * FROM worked EXCEPT SELECT * FROM kept)) || '; the best lowers ' || (SELECT max(lowered) FROM kept) || ' points on ' || (SELECT (array_agg(assets ORDER BY lowered DESC, fix_id))[1] FROM kept) || ' assets; the one with the most findings (' || (SELECT max(findings) FROM kept) || ') lowers ' || (SELECT (array_agg(lowered ORDER BY findings DESC, fix_id))[1] FROM kept);"
} > "$STAGE/fact.sql"; chmod a+r "$STAGE/fact.sql"
psqlm "-At -f $STAGE/fact.sql" | grep -v -e '^SET$' -e '^SELECT' -e ',01a' -e '^[0-9a-f-]*$' | sed 's/^/     /'
fi

if part 3; then
echo "== 3. keeping the rows as assets are worked out again (as the owner; one statement a batch)"
for N in 1000 20000; do
echo "-- $N assets"
sql "SET ROLE m16_owner; SELECT count(*), sum(sc) FROM ($(FB_PICK $N)) f; SELECT count(*) FROM m16.asset_fix_impact k JOIN m16.asset_pick p ON p.asset_id = k.asset_id WHERE p.n <= $N;" >/dev/null
timed "  their scores worked out, nothing written (what is paid today)" "SET ROLE m16_owner; WITH f AS ($(FB_PICK $N)), now AS (SELECT asset_id, count(*) FILTER (WHERE rk <= 2) AS hi, max(sc * 10 + 4 - rk) AS top FROM f GROUP BY asset_id) SELECT 'assets ' || count(*) || ', scores that differ from the stored ones ' || count(*) FILTER (WHERE round($(BASE now.top now.hi) * $COEF) <> a.score) FROM now JOIN m16.asset_score a ON a.asset_id = now.asset_id;"
timed "  with what each fix lowers, against the kept rows: nothing differs" "SET ROLE m16_owner; $(KEEP $N)"
sql "SET ROLE m16_owner; UPDATE m16.asset_fix_impact k SET lowered = lowered + 1 FROM m16.asset_pick p WHERE p.n <= $N AND k.asset_id = p.asset_id AND k.fix_id IN (SELECT fix_id FROM m16.asset_fix_impact k2 WHERE k2.asset_id = k.asset_id ORDER BY fix_id LIMIT 1);" >/dev/null
timed "  the same after one row of each asset was made wrong: one row an asset is written" "SET ROLE m16_owner; $(KEEP $N)"
sql "SET ROLE m16_owner; DELETE FROM m16.asset_fix_impact k USING m16.asset_pick p WHERE p.n <= $N AND k.asset_id = p.asset_id;" >/dev/null
timed "  the same after their rows were taken away: every row is written" "SET ROLE m16_owner; $(KEEP $N)"
done
sql "VACUUM (ANALYZE) m16.asset_fix_impact;"
echo "after it: rows $(one "SELECT count(*) FROM m16.asset_fix_impact"), the table $(one "SELECT pg_size_pretty(pg_relation_size('m16.asset_fix_impact'))")"
fi
