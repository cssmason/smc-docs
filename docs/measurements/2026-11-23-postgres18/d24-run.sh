#!/usr/bin/env bash
# D24 (FEAT-0035, FEAT-0036): fixes, on the findings of D21 and the scores of D19 and D20 (run d21-run.sh first).
# Asked: a finding carries the fix that takes it away. How long does it take to list and count the findings of one
# fix; to list the fixes of a scope with how many findings and assets each has there; and to say which fix would
# lower the scores of the assets of a scope the most (each asset worked out again without the findings of the fix).
# And how many tasks there would be when findings are grouped by their fix instead of by their weakness.
# Reads: one client, 3 seconds a cell, as the role of a module under the row policy.
# PARTS="1" runs only that part; SKIP_SETUP=1 keeps the tables of the last run.
set -euo pipefail
cd "$(dirname "$0")"; . ./lib.sh; mkdir -p gen
part() { case " ${PARTS:-0 1 2 3 4} " in *" $1 "*) return 0 ;; *) return 1 ;; esac; }
one() { psqlm "-At -c \"$1\""; }
mk() { # mk <zones in scope> <sql>: a transaction as a module with that scope
  { printf 'BEGIN;\nSET LOCAL ROLE m16_module;\n'
    printf "SELECT set_config('app.zones', (SELECT zones FROM m16.scope_set WHERE n = %s), true);\n" "$1"
    printf '%s\nCOMMIT;\n' "$2"; } > gen/d24-cell.sql
}
cell() { bench gen/d24-cell.sql 1 "${SECS:-3}" | sed 's/.* tps, //; s/ ms//'; }
row() { local out="" n; for n in 0 1 20 100 1000; do mk "$n" "$2"; out="$out $(printf '%9s' "$(cell)")"; done; printf '%-78s%s\n' "$1" "$out"; }
head4() { printf '%-78s %9s %9s %9s %9s %9s\n' "$1 (ms per transaction)" "small" "1 zone" "20" "100" "1,000"; }
facts() { # facts <label> <sql giving one value>: the value in each of the five scopes
  local out="" n; for n in 0 1 20 100 1000; do
    { printf 'SET ROLE m16_module;\n'; printf "SELECT set_config('app.zones', (SELECT zones FROM m16.scope_set WHERE n = %s), false);\n" "$n"; printf '%s\n' "$2"; } > "$STAGE/fact.sql"; chmod a+r "$STAGE/fact.sql"
    out="$out $(printf '%9s' "$(psqlm "-At -f $STAGE/fact.sql" | tail -1)")"; done
  printf '%-78s%s\n' "$1" "$out"
}
[ "${SKIP_SETUP:-0}" = 1 ] || psqlf d24-setup.sql >/dev/null

RANK() { echo "CASE $1 WHEN 'critical' THEN 1 WHEN 'high' THEN 2 WHEN 'medium' THEN 3 ELSE 4 END"; }
# what a finding counts as in the score of its asset, as in D19
COUNTED_SCORE="CASE WHEN c.score_effect = 'residual' THEN LEAST(s.score, CASE c.residual_risk WHEN 'high' THEN 70 WHEN 'medium' THEN 45 ELSE 20 END) ELSE s.score END"
COUNTED_RANK="CASE WHEN c.score_effect = 'residual' THEN GREATEST($(RANK c.severity), CASE c.residual_risk WHEN 'high' THEN 2 WHEN 'medium' THEN 3 ELSE 4 END) ELSE $(RANK c.severity) END"
COUNTS="(c.score_effect IS NULL OR c.score_effect <> 'excluded')"
# the base score of an asset out of the best finding (score * 10 + 4 - rank) and how many are high or above
BASE() { echo "LEAST(100, ($1) / 10 + LEAST(10, 2 * (($2) - CASE WHEN 4 - ($1) % 10 <= 2 THEN 1 ELSE 0 END)))"; }
# (a) the open findings of the scope that count, each with its fix (or none), read from the rows of the findings
F="SELECT c.asset_id, x.fix_id, ($COUNTED_SCORE) AS sc, ($COUNTED_RANK) AS rk
   FROM m16.core_finding c
   JOIN m16.weakness_score s ON s.weakness_id = c.subject_id
   LEFT JOIN m16.finding_fix x ON x.finding_id = c.id
   WHERE c.state = 'open' AND $COUNTS"
# (b) the same, read from an index that holds what the scores need
FB="SELECT c.asset_id, c.fix_id, ($COUNTED_SCORE) AS sc, ($COUNTED_RANK) AS rk
    FROM m16.finding_brief c JOIN m16.weakness_score s ON s.weakness_id = c.subject_id
    WHERE $COUNTS"
# Each asset with each of its fixes: what the asset scores now and what it would score without the findings of the
# fix. The best finding of the rest is the best of the other groups: the second best group when the fix holds the best.
IMPACT() { # IMPACT <findings> <where the asset comes from: its criticality and exposure> <condition joining it>
  echo "WITH f AS ($1),
  g AS (SELECT asset_id, fix_id, count(*) AS n, count(*) FILTER (WHERE rk <= 2) AS hi, max(sc * 10 + 4 - rk) AS top FROM f GROUP BY asset_id, fix_id),
  r AS (SELECT g.*, sum(n) OVER w AS n_all, sum(hi) OVER w AS hi_all, max(top) OVER w AS top_all,
               row_number() OVER (PARTITION BY asset_id ORDER BY top DESC, fix_id) AS pos,
               nth_value(top, 2) OVER (PARTITION BY asset_id ORDER BY top DESC, fix_id ROWS BETWEEN UNBOUNDED PRECEDING AND UNBOUNDED FOLLOWING) AS top_2nd
        FROM g WINDOW w AS (PARTITION BY asset_id)),
  calc AS (SELECT r.fix_id, r.asset_id, r.n, a.criticality_rank,
                  round($(BASE r.top_all r.hi_all) * $COEF) AS now,
                  CASE WHEN r.n_all = r.n THEN 0
                       ELSE round($(BASE "CASE WHEN r.pos = 1 THEN r.top_2nd ELSE r.top_all END" "r.hi_all - r.hi") * $COEF) END AS then_
           FROM r $2 WHERE r.fix_id IS NOT NULL)
  SELECT fix_id, sum(n) AS findings, count(*) AS assets, count(*) FILTER (WHERE criticality_rank = 1) AS critical_assets,
         sum(now - then_) AS lowered, count(*) FILTER (WHERE now > then_) AS assets_lowered
  FROM calc GROUP BY fix_id"
}
COEF="(ARRAY[1, 0.9, 0.75, 0.6, 0.75])[a.criticality_rank] * CASE z.exposure WHEN 'internet-facing' THEN 1 ELSE 0.85 END"
IMPACT_ROWS=$(IMPACT "$F" "JOIN m16.asset a ON a.id = r.asset_id JOIN m16.zone z ON z.id = a.zone_id")
COEF="(ARRAY[1, 0.9, 0.75, 0.6, 0.75])[a.criticality_rank] * CASE a.exposure WHEN 'internet-facing' THEN 1 ELSE 0.85 END"
IMPACT_INDEX=$(IMPACT "$FB" "JOIN m16.asset_score a ON a.asset_id = r.asset_id")

if part 0; then
echo "== 0. the data"
echo "open findings $(one "SELECT count(*) FROM m16.finding_detail WHERE state = 'open'"), with a fix $(one "SELECT count(*) FROM m16.finding_fix") ($(one "SELECT pg_size_pretty(pg_table_size('m16.finding_fix'))") beside the findings, the two indexes $(one "SELECT pg_size_pretty(pg_relation_size('m16.finding_fix_list'))") and $(one "SELECT pg_size_pretty(pg_relation_size('m16.finding_fix_zone'))")); fixes $(one "SELECT count(*) FROM m16.remediation"), with an open finding $(one "SELECT count(DISTINCT fix_id) FROM m16.finding_fix")"
echo "findings of one fix: $(one "SELECT 'the most ' || max(c) || ', the middle one ' || (percentile_disc(0.5) WITHIN GROUP (ORDER BY c)) || ', the fewest ' || min(c) FROM (SELECT count(*) c FROM m16.finding_fix GROUP BY fix_id) t"); assets of one fix: $(one "SELECT 'the most ' || max(c) || ', the middle one ' || (percentile_disc(0.5) WITHIN GROUP (ORDER BY c)) FROM (SELECT count(DISTINCT asset_id) c FROM m16.finding_fix GROUP BY fix_id) t")"
facts "open findings with a fix in the scope" "SELECT count(*) FROM m16.finding_fix;"
facts "fixes with a finding in the scope" "SELECT count(DISTINCT fix_id) FROM m16.finding_fix;"
facts "assets with a finding that has a fix" "SELECT count(DISTINCT asset_id) FROM m16.finding_fix;"
fi

FMAX=$(one "SELECT fix_id FROM m16.finding_fix GROUP BY fix_id ORDER BY count(*) DESC, fix_id LIMIT 1")
FMID=$(one "SELECT fix_id FROM (SELECT fix_id, count(*) c FROM m16.finding_fix GROUP BY fix_id) t ORDER BY abs(c - (SELECT percentile_disc(0.5) WITHIN GROUP (ORDER BY c2) FROM (SELECT count(*) c2 FROM m16.finding_fix GROUP BY fix_id) u)), fix_id LIMIT 1")

if part 1; then
echo "== 1. the findings of one fix"
head4 "a page of them, the most severe first"
row "the fix with the most findings" "SELECT finding_id FROM m16.finding_fix WHERE fix_id = '$FMAX' ORDER BY severity_rank, first_seen_at, finding_id LIMIT 51;"
row "a fix with the middle number of findings" "SELECT finding_id FROM m16.finding_fix WHERE fix_id = '$FMID' ORDER BY severity_rank, first_seen_at, finding_id LIMIT 51;"
head4 "how many, and on how many assets"
row "the fix with the most findings" "SELECT count(*), count(DISTINCT asset_id) FROM m16.finding_fix WHERE fix_id = '$FMAX';"
row "a fix with the middle number of findings" "SELECT count(*), count(DISTINCT asset_id) FROM m16.finding_fix WHERE fix_id = '$FMID';"
facts "findings of the fix with the most, in the scope" "SELECT count(*) FROM m16.finding_fix WHERE fix_id = '$FMAX';"
fi

if part 2; then
echo "== 2. the fixes of a scope, with how many findings and assets each has there"
head4 "the 51 with the most findings"
row "gathered from the findings of the zones" "SELECT fix_id, count(*) AS findings, count(DISTINCT asset_id) AS assets FROM m16.finding_fix GROUP BY fix_id ORDER BY findings DESC, fix_id LIMIT 51;"
head4 "how many fixes there are"
row "gathered from the findings of the zones" "SELECT count(DISTINCT fix_id) FROM m16.finding_fix;"
fi

if part 3; then
echo "== 3. which fix lowers the scores of the assets of a scope the most"
facts "open findings in the scope (with a fix or not)" "SELECT count(*) FROM m16.finding_brief;"
head4 "the 51 fixes that lower the most: every asset worked out without each of its fixes"
row "(a) from the rows of the findings" "$IMPACT_ROWS ORDER BY lowered DESC, fix_id LIMIT 51;"
row "(b) from an index that holds what the scores need, and the stored score of each asset" "$IMPACT_INDEX ORDER BY lowered DESC, fix_id LIMIT 51;"
head4 "reading the findings that count, with their scores and fixes"
row "(a) from the rows of the findings" "SELECT count(*), count(fix_id), sum(sc) FROM ($F) f;"
row "(b) from the index" "SELECT count(*), count(fix_id), sum(sc) FROM ($FB) f;"
echo "the index: $(one "SELECT pg_size_pretty(pg_relation_size('m16.finding_brief_zone'))") for $(one "SELECT count(*) FROM m16.finding_brief") open findings"
{ printf 'SET ROLE m16_module;\n'; printf "SELECT set_config('app.zones', (SELECT zones FROM m16.scope_set WHERE n = 20), false);\n"
  printf 'CREATE TEMP TABLE imp AS %s;\n' "$IMPACT_INDEX"
  printf '%s\n' "SELECT 'fixes ' || count(*) || ', that lower a score ' || count(*) FILTER (WHERE lowered > 0) || '; the best lowers ' || max(lowered) || ' points on ' || (array_agg(assets ORDER BY lowered DESC, fix_id))[1] || ' assets with ' || (array_agg(findings ORDER BY lowered DESC, fix_id))[1] || ' findings; the fix with the most findings (' || max(findings) || ') lowers ' || (array_agg(lowered ORDER BY findings DESC, fix_id))[1] FROM imp;"
  printf '%s\n' "SELECT 'the two ways give the same rows: ' || (NOT EXISTS (SELECT * FROM imp EXCEPT SELECT * FROM ($IMPACT_ROWS) t) AND NOT EXISTS (SELECT * FROM ($IMPACT_ROWS) t EXCEPT SELECT * FROM imp));"
  # the score worked out here against the stored score of each asset, and the best fix against a plain recount
  printf '%s\n' "WITH f AS ($FB), now AS (SELECT asset_id, count(*) FILTER (WHERE rk <= 2) AS hi, max(sc * 10 + 4 - rk) AS top FROM f GROUP BY asset_id)
    SELECT 'assets whose score worked out here is not the stored one: ' || count(*) FILTER (WHERE round($(BASE now.top now.hi) * $COEF) <> a.score) || ' of ' || count(*) FROM now JOIN m16.asset_score a ON a.asset_id = now.asset_id;"
  printf '%s\n' "WITH best AS (SELECT fix_id, lowered FROM imp ORDER BY lowered DESC, fix_id LIMIT 1),
    touched AS (SELECT DISTINCT c.asset_id FROM m16.finding_brief c, best b WHERE c.fix_id = b.fix_id),
    rest AS (SELECT f.asset_id, count(*) FILTER (WHERE rk <= 2) AS hi, max(sc * 10 + 4 - rk) AS top FROM ($FB) f, best b
             WHERE f.asset_id IN (SELECT asset_id FROM touched) AND f.fix_id IS DISTINCT FROM b.fix_id GROUP BY f.asset_id)
    SELECT 'the best fix, each of its assets worked out again without it: ' || sum(a.score - coalesce(round($(BASE rest.top rest.hi) * $COEF), 0)) || ' points, the ranking says ' || (SELECT lowered FROM best)
    FROM touched x JOIN m16.asset_score a ON a.asset_id = x.asset_id LEFT JOIN rest ON rest.asset_id = x.asset_id;"
} > "$STAGE/fact.sql"; chmod a+r "$STAGE/fact.sql"
echo "in the scope of 20 zones:"; psqlm "-At -f $STAGE/fact.sql" | grep -v -e '^SET$' -e '^SELECT' -e ',01a' -e '^[0-9a-f-]*$' | sed 's/^/     /'
fi

if part 4; then
echo "== 4. how many tasks: the open findings that are high or above, one task for a key and a zone (groups left aside)"
echo "keyed by the weakness: $(one "SELECT count(*) FROM (SELECT DISTINCT d.weakness_id, d.zone_id FROM m16.finding_detail d WHERE d.state = 'open' AND d.severity_rank <= 2) t"); keyed by the fix, by the weakness where there is none: $(one "SELECT count(*) FROM (SELECT DISTINCT coalesce(x.fix_id, d.weakness_id), d.zone_id FROM m16.finding_detail d LEFT JOIN m16.finding_fix x ON x.finding_id = d.id WHERE d.state = 'open' AND d.severity_rank <= 2) t"); findings $(one "SELECT count(*) FROM m16.finding_detail WHERE state = 'open' AND severity_rank <= 2")"
fi
