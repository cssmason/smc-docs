#!/usr/bin/env bash
# D19 (FEAT-0031): exceptions and mute rules meet the scores, on the data of D16 to D18 (run d18-run.sh first).
# An exception leaves three things on a finding: its disposition, the effect on the compliance rate, and now the effect
# on the score (left out, counted by the residual risk, or counted as before). The score of an asset counts each finding
# by that. What it costs: to work every asset out with the exceptions counted in; an exception that takes effect on
# 5,000 findings and runs out again, with the assets that follow; findings that were just registered, each looked at
# against 2,000 exceptions and 1,000 mute rules in effect; a mute rule applied to a zone; a weakness that becomes known
# to be exploited while 30,000 of its findings are muted; and the reads that show what a finding counts as.
# One client; reads 3 s per cell, callers with 1, 20, 100 and 1,000 zones in scope. PARTS="3" runs only that part.
# Parts 1 to 4 write; each of their lines ran once.
set -euo pipefail
cd "$(dirname "$0")"; . ./lib.sh; mkdir -p gen
part() { case " ${PARTS:-0 1 2 3 4 5} " in *" $1 "*) return 0 ;; *) return 1 ;; esac; }
one() { psqlm "-At -c \"$1\""; }
sql() { # stops the script when the statement fails, so that no line is printed for work that was not done
  local out; printf 'SET client_min_messages = warning;\n%s\n' "$1" > "$STAGE/run.sql"; chmod a+r "$STAGE/run.sql"
  out=$(psqlm "-At -f $STAGE/run.sql") || { echo "a statement failed: see the error above" >&2; exit 1; }
  printf '%s\n' "$out" | grep -v -e '^SET$' -e '^DO$' -e '^COMMIT$' -e '^BEGIN$' -e '^$' || true
}
lsn() { one "SELECT pg_current_wal_lsn()"; }
timed() { # timed <label> <sql>: one run, wall time and WAL written
  local a b t0 t1; a=$(lsn); t0=$(date +%s.%N); sql "$2" >/dev/null; t1=$(date +%s.%N); b=$(lsn)
  printf '%-100s %8.0f ms %10s WAL\n' "$1" "$(echo "($t1 - $t0) * 1000" | bc -l)" "$(one "SELECT pg_size_pretty(pg_wal_lsn_diff('$b', '$a'))")"
}
now() { one "SELECT clock_timestamp()"; }
[ "${SKIP_SETUP:-0}" = 1 ] || psqlf d19-setup.sql >/dev/null 2>&1

RANK() { echo "CASE $1 WHEN 'critical' THEN 1 WHEN 'high' THEN 2 WHEN 'medium' THEN 3 ELSE 4 END"; }
# What a finding counts as in the score of its asset. Under a compensating control: the score of the residual risk
# (high 70, medium 45, low 20), never more than its own score, and the less severe of its severity and that risk.
COUNTED_SCORE="CASE WHEN c.score_effect = 'residual' THEN LEAST(s.score, CASE c.residual_risk WHEN 'high' THEN 70 WHEN 'medium' THEN 45 ELSE 20 END) ELSE s.score END"
COUNTED_RANK="CASE WHEN c.score_effect = 'residual' THEN GREATEST($(RANK c.severity), CASE c.residual_risk WHEN 'high' THEN 2 WHEN 'medium' THEN 3 ELSE 4 END) ELSE $(RANK c.severity) END"
# a false positive is left out
COUNTS="(c.score_effect IS NULL OR c.score_effect <> 'excluded')"
# The open findings of some assets, gathered by asset (as in D18: the highest score and the severity that goes with it
# come out of one max()). plain: as D18 did, exceptions not looked at.
AGG() { # AGG <condition on the finding c> [plain]
  local score=$COUNTED_SCORE rank=$COUNTED_RANK left="AND $COUNTS"
  if [ "${2:-}" = plain ]; then score="s.score"; rank=$(RANK c.severity); left=""; fi
  echo "SELECT c.asset_id, count(*) AS open_count, count(*) FILTER (WHERE $rank <= 2) AS high_count, max(($score) * 10 + 4 - ($rank)) AS top
        FROM m16.core_finding c JOIN m16.asset a ON a.id = c.asset_id AND a.zone_id = c.zone_id
        JOIN m16.weakness_score s ON s.weakness_id = c.subject_id
        WHERE c.state = 'open' $left AND $1 GROUP BY c.asset_id"
}
STORE() { # STORE <condition on the finding c> [plain]: the formula of the draft in SQL, a row written only when it changed
  echo "WITH g AS ($(AGG "$1" "${2:-}")),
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
# an asset with no finding that counts has no score
GONE() { # GONE <condition on the row t> [plain]
  local left="AND $COUNTS"; [ "${2:-}" = plain ] && left=""
  echo "DELETE FROM m16.asset_score t WHERE $1 AND NOT EXISTS (SELECT 1 FROM m16.core_finding c WHERE c.asset_id = t.asset_id AND c.zone_id = t.zone_id AND c.state = 'open' $left);"
}
rewritten() { one "SELECT count(*) FROM m16.asset_score WHERE updated_at > '$1'"; }
levels() { one "SELECT string_agg(level_rank || ': ' || c, ', ' ORDER BY level_rank) FROM (SELECT level_rank, count(*) c FROM m16.asset_score GROUP BY 1) t"; }
# The disposition of some findings, from the exceptions and mute rules in effect that cover them: under an exception the
# one with the strongest effect, then the one decided first; else muted by the rule that matched first; else none. A
# finding is written, with an event and a delivery for each of four subscribers, only where one of the five values changed.
DISPOSE() { # DISPOSE <sql giving finding_id, each once>
  echo "WITH f AS ($1),
    g AS (SELECT DISTINCT ON (v.finding_id) v.finding_id, r.id AS ref, r.rate_effect, r.score_effect, CASE WHEN r.score_effect = 'residual' THEN r.residual_risk END AS residual_risk
          FROM f JOIN m16.exception_coverage v ON v.finding_id = f.finding_id AND v.ended_at IS NULL
          JOIN m16.exception_request r ON r.id = v.request_id AND r.state = 'active'
          ORDER BY v.finding_id, CASE r.rate_effect WHEN 'excluded' THEN 1 WHEN 'compliant' THEN 2 ELSE 3 END, r.decided_at, r.n),
    m AS (SELECT DISTINCT ON (mm.finding_id) mm.finding_id, mm.mute_rule_id AS ref
          FROM f JOIN m16.mute_match mm ON mm.finding_id = f.finding_id AND mm.ended_at IS NULL
          JOIN m16.mute_rule mr ON mr.id = mm.mute_rule_id AND mr.state = 'active'
          ORDER BY mm.finding_id, mm.matched_at, mr.created_at, mr.n),
    want AS (SELECT f.finding_id, CASE WHEN g.finding_id IS NOT NULL THEN 'excepted' WHEN m.finding_id IS NOT NULL THEN 'muted' ELSE 'none' END AS disposition,
                    coalesce(g.ref, m.ref) AS ref, g.rate_effect, g.score_effect, g.residual_risk
             FROM f LEFT JOIN g ON g.finding_id = f.finding_id LEFT JOIN m ON m.finding_id = f.finding_id),
    u AS (UPDATE m16.core_finding c
          SET disposition = w.disposition, disposition_ref = w.ref, rate_effect = w.rate_effect, score_effect = w.score_effect, residual_risk = w.residual_risk,
              updated_at = now(), version = c.version + 1
          FROM want w
          WHERE c.id = w.finding_id
            AND (c.disposition, c.disposition_ref, c.rate_effect, c.score_effect, c.residual_risk) IS DISTINCT FROM (w.disposition, w.ref, w.rate_effect, w.score_effect, w.residual_risk)
          RETURNING c.id, c.zone_id, c.version, c.disposition, c.disposition_ref, c.rate_effect, c.score_effect),
    e AS (INSERT INTO m16.outbox (name, entity_kind, entity_id, entity_version, payload)
          SELECT 'smc.core.finding-disposition-changed', 'finding', id, version,
                 jsonb_build_object('kind', 'vulnerability', 'zoneId', zone_id, 'disposition', disposition, 'dispositionRef', disposition_ref, 'rateEffect', rate_effect, 'scoreEffect', score_effect)
          FROM u RETURNING id)
    INSERT INTO m16.outbox_delivery (event_id, subscriber) SELECT e.id, x.s FROM e CROSS JOIN (VALUES ('workflow'), ('compliance'), ('connectivity'), ('scoring')) x(s);"
}
# The exceptions in effect whose scope is a condition (a weakness in a zone and those under it, a weakness on an asset,
# a whole weakness), for findings they do not cover yet.
COVER() { # COVER <sql giving finding ids>
  echo "INSERT INTO m16.exception_coverage (request_id, finding_id, zone_id, is_after_approval)
        SELECT r.id, c.id, c.zone_id, true
        FROM m16.core_finding c JOIN m16.exception_request r ON r.subject_kind = c.subject_kind AND r.subject_id = c.subject_id AND r.state = 'active'
        WHERE c.id IN ($1) AND c.state = 'open'
          AND (r.scope_kind = 'weakness'
            OR (r.scope_kind = 'zone' AND EXISTS (SELECT 1 FROM m16.zone_under u WHERE u.zone_id = c.zone_id AND u.under_id = r.scope_zone_id))
            OR (r.scope_kind = 'asset' AND EXISTS (SELECT 1 FROM m16.exception_scope_asset sa WHERE sa.request_id = r.id AND sa.asset_id = c.asset_id)))
        ON CONFLICT (request_id, finding_id) WHERE ended_at IS NULL DO NOTHING;"
}
KNOWN="NOT EXISTS (SELECT 1 FROM m16.weakness w WHERE w.id = c.subject_id AND w.known_exploited)"
# The mute rules in effect over the zone of each finding, for findings they do not match yet. A finding of the highest
# severity matches none; nor does one whose weakness is known to be exploited (left out with a second argument).
MATCH() { # MATCH <sql giving finding ids> [anything: without the look at the weakness]
  local known="AND $KNOWN"; [ -n "${2:-}" ] && known=""
  echo "INSERT INTO m16.mute_match (mute_rule_id, finding_id, zone_id)
        SELECT m.id, c.id, c.zone_id
        FROM m16.core_finding c JOIN m16.zone_under u ON u.zone_id = c.zone_id JOIN m16.mute_rule m ON m.zone_id = u.under_id AND m.state = 'active'
        WHERE c.id IN ($1) AND c.state = 'open' AND c.severity <> 'critical' AND $(RANK c.severity) >= m.max_severity_rank
          AND (m.subject_id IS NULL OR m.subject_id = c.subject_id) $known
        ON CONFLICT (mute_rule_id, finding_id) WHERE ended_at IS NULL DO NOTHING;"
}
events() { one "SELECT count(*) FROM m16.outbox"; }
mk() { # mk <file> <zones in scope> <sql> [settings]
  { printf '\\set b random(0, 99)\n\\set fb random(0, 199)\nBEGIN;\nSET LOCAL ROLE m16_module;\n'
    printf "SELECT set_config('app.zones', (SELECT zones FROM m16.scope_set WHERE n = %s), true);\n" "$2"
    for s in ${4:-}; do case $s in *=*) printf 'SET LOCAL %s;\n' "${s/=/ = }" ;; *) printf 'SET LOCAL %s = off;\n' "$s" ;; esac; done
    printf '%s\nCOMMIT;\n' "$3"; } > "gen/$1.sql"
}
cell() { bench "gen/$1.sql" 1 "${SECS:-3}" | sed 's/.* tps, //; s/ ms//'; }
row() { local out="" n; for n in 1 20 100 1000; do mk "d19-cell" "$n" "$2" "${3:-}"; out="$out $(printf '%9s' "$(cell d19-cell)")"; done; printf '%-74s%s\n' "$1" "$out"; }
head4() { printf '%-74s %9s %9s %9s %9s\n' "$1 (ms per transaction)" "1 zone" "20" "100" "1,000"; }
plain_ms() { printf '%s\n' "$2" > "gen/d19-plain.sql"; printf '%-100s %8s ms\n' "$1" "$(cell d19-plain)"; }

if part 0; then
echo "== 0. the data"
echo "open findings: $(one "SELECT count(*) FROM m16.core_finding WHERE state = 'open'"); assets with a score: $(one "SELECT count(*) FROM m16.asset_score")"
echo "exceptions in effect: $(one "SELECT count(*) FROM m16.exception_request WHERE state = 'active'") ($(one "SELECT string_agg(scope_kind || ' ' || c, ', ' ORDER BY scope_kind) FROM (SELECT scope_kind, count(*) c FROM m16.exception_request GROUP BY 1) t")); rows of coverage: $(one "SELECT count(*) FROM m16.exception_coverage"); the most one covers: $(one "SELECT max(c) FROM (SELECT count(*) c FROM m16.exception_coverage GROUP BY request_id) t")"
echo "mute rules in effect: $(one "SELECT count(*) FROM m16.mute_rule WHERE state = 'active'"); matches: $(one "SELECT count(*) FROM m16.mute_match"); the most one matches: $(one "SELECT max(c) FROM (SELECT count(*) c FROM m16.mute_match GROUP BY mute_rule_id) t")"
echo "open findings by disposition: $(one "SELECT string_agg(d || ' ' || c, ', ' ORDER BY d) FROM (SELECT disposition || CASE WHEN score_effect IS NULL THEN '' ELSE ' (' || score_effect || coalesce(' ' || residual_risk, '') || ')' END d, count(*) c FROM m16.core_finding WHERE state = 'open' GROUP BY 1) t")"
echo "open findings of a weakness known to be exploited: $(one "SELECT count(*) FROM m16.core_finding c WHERE c.state = 'open' AND NOT $KNOWN"), of them high or lower (a rule could have matched them): $(one "SELECT count(*) FROM m16.core_finding c WHERE c.state = 'open' AND c.severity <> 'critical' AND NOT $KNOWN")"
fi

if part 1; then
echo "== 1. every asset worked out, with the exceptions counted in"
sql "$(STORE "true" plain) $(GONE "true" plain)" >/dev/null
echo "before, exceptions not looked at: $(one "SELECT count(*) FROM m16.asset_score") assets with a score; by level: $(levels)"
timed "gathering the open findings by asset, exceptions not looked at (as D18)" "SELECT count(*), sum(open_count) FROM ($(AGG "true" plain)) g;"
timed "gathering them with what each finding counts as" "SELECT count(*), sum(open_count) FROM ($(AGG "true")) g;"
timed "every asset worked out as D18 did, nothing changed: no row written" "$(STORE "true" plain) $(GONE "true" plain)"
t0=$(now)
timed "every asset worked out and stored with what each finding counts as, one statement" "$(STORE "true") $(GONE "true")"
echo "   asset scores rewritten: $(rewritten "$t0"); assets with a score now: $(one "SELECT count(*) FROM m16.asset_score"); by level: $(levels)"
sql "VACUUM (ANALYZE) m16.asset_score;" >/dev/null
timed "again with nothing changed: no row written" "$(STORE "true") $(GONE "true")"
# The planner takes the join of findings to assets on two columns (the asset and its zone) for 6,500 rows where there are
# 2.5 million, and with the extra condition it then fetches the score of the weakness of each finding through the index.
# The line above is that plan; this one is the plan it chose for the statement of D18 (hash joins throughout).
timed "the same with nested loops switched off for the statement" "BEGIN; SET LOCAL enable_nestloop = off; $(STORE "true") $(GONE "true") COMMIT;"
BATCH="c.asset_id = ANY ((SELECT ids FROM m16.asset_pick WHERE b = turn)::uuid[])"
timed "100 batches of 1,000 assets from the queue, a transaction each, nothing changed" "DO \$\$ BEGIN FOR turn IN 0..99 LOOP $(STORE "$BATCH") $(GONE "t.asset_id = ANY ((SELECT ids FROM m16.asset_pick WHERE b = turn)::uuid[])") COMMIT; END LOOP; END \$\$;"
fi

if part 2; then
echo "== 2. an exception takes effect and runs out"
N0="(SELECT id FROM m16.weakness WHERE n = 0)"
MED="(SELECT subject_id FROM m16.subject_open ORDER BY abs(open_count - 68), subject_id LIMIT 1)"
UNDER() { echo "AND c.zone_id IN (SELECT zone_id FROM m16.zone_under WHERE under_n = $1)"; }
WOULD() { echo "SELECT count(*) FROM m16.core_finding c WHERE c.subject_kind = 'weakness' AND c.subject_id = $1 AND c.state = 'open' ${2:-};"; }
echo "what a request would cover, counted when it is previewed and when it is submitted:"
plain_ms "  a weakness of the median ($(one "$(WOULD "$MED")") open findings), every zone" "$(WOULD "$MED")"
plain_ms "  the most common weakness ($(one "$(WOULD "$N0")") open findings) in one zone: $(one "$(WOULD "$N0" "$(UNDER 555)")")" "$(WOULD "$N0" "$(UNDER 555)")"
plain_ms "  the same in a zone and the ten under it: $(one "$(WOULD "$N0" "$(UNDER 55)")")" "$(WOULD "$N0" "$(UNDER 55)")"
plain_ms "  the same in a top zone, 111 zones: $(one "$(WOULD "$N0" "$(UNDER 5)")") (more than a request may cover)" "$(WOULD "$N0" "$(UNDER 5)")"
# the weakness with the most open findings a request may cover (5,000) among those that score 70 or more
W=$(one "SELECT so.subject_id FROM m16.subject_open so JOIN m16.weakness_score s ON s.weakness_id = so.subject_id WHERE so.open_count <= 5000 AND s.score >= 70 AND NOT EXISTS (SELECT 1 FROM m16.exception_request r WHERE r.subject_id = so.subject_id AND r.scope_kind = 'weakness') ORDER BY so.open_count DESC, so.subject_id LIMIT 1")
NW=$(one "$(WOULD "'$W'")")
plain_ms "  a whole weakness with $NW open findings (score $(one "SELECT score FROM m16.weakness_score WHERE weakness_id = '$W'"))" "$(WOULD "'$W'")"
R=$(one "INSERT INTO m16.exception_request (n, kind, subject_id, scope_kind, rate_effect, score_effect, residual_risk, decided_at) VALUES (9001, 'compensating', '$W', 'weakness', 'compliant', 'residual', 'medium', now()) RETURNING id" | head -1)
OF_R="c.asset_id IN (SELECT asset_id FROM m16.pending_asset)"
follow() { # the events of the last step reach scoring: the asset of each finding is queued, the worker works the queue out
  timed "   scoring: the asset of each of those findings into its queue" "INSERT INTO m16.pending_asset (asset_id) SELECT DISTINCT c.asset_id FROM m16.outbox o JOIN m16.core_finding c ON c.id = o.entity_id ON CONFLICT DO NOTHING;"
  local n t0; n=$(one "SELECT count(*) FROM m16.pending_asset"); t0=$(now)
  timed "   scoring: the $n assets of the queue worked out" "BEGIN; $(STORE "$OF_R") $(GONE "t.asset_id IN (SELECT asset_id FROM m16.pending_asset)") DELETE FROM m16.pending_asset; COMMIT;"
  echo "   asset scores rewritten: $(rewritten "$t0") of $n"
  sql "TRUNCATE m16.outbox, m16.outbox_delivery;" >/dev/null
}
echo "a compensating control (residual risk medium) for that whole weakness:"
timed "it takes effect: a row of coverage and the disposition of each finding, one transaction" "BEGIN; INSERT INTO m16.exception_coverage (request_id, finding_id, zone_id) SELECT '$R', c.id, c.zone_id FROM m16.core_finding c WHERE c.subject_kind = 'weakness' AND c.subject_id = '$W' AND c.state = 'open'; $(DISPOSE "SELECT finding_id FROM m16.exception_coverage WHERE request_id = '$R' AND ended_at IS NULL") COMMIT;"
echo "   findings written, an event each: $(events) of $NW; deliveries: $(one "SELECT count(*) FROM m16.outbox_delivery")"
follow
timed "it runs out: its coverage ended, the dispositions again, one transaction" "BEGIN; UPDATE m16.exception_request SET state = 'expired' WHERE id = '$R'; UPDATE m16.exception_coverage SET ended_at = now() WHERE request_id = '$R' AND ended_at IS NULL; $(DISPOSE "SELECT finding_id FROM m16.exception_coverage WHERE request_id = '$R'") COMMIT;"
echo "   findings written: $(events)"
follow
R2=$(one "INSERT INTO m16.exception_request (n, kind, subject_id, scope_kind, rate_effect, score_effect, decided_at) VALUES (9002, 'false-positive', (SELECT id FROM m16.weakness WHERE n = 1), 'finding', 'excluded', 'excluded', now()) RETURNING id" | head -1)
echo "a false positive that names 200 findings:"
timed "it takes effect" "BEGIN; INSERT INTO m16.exception_coverage (request_id, finding_id, zone_id) SELECT '$R2', c.id, c.zone_id FROM m16.core_finding c WHERE c.subject_kind = 'weakness' AND c.subject_id = (SELECT id FROM m16.weakness WHERE n = 1) AND c.state = 'open' AND c.disposition = 'none' ORDER BY c.id LIMIT 200; $(DISPOSE "SELECT finding_id FROM m16.exception_coverage WHERE request_id = '$R2' AND ended_at IS NULL") COMMIT;"
echo "   findings written: $(events)"
follow
fi

if part 3; then
echo "== 3. findings that were just registered: 200 batches of 500, a transaction each"
B="SELECT unnest(ids) FROM m16.finding_pick WHERE b = turn"
BF="SELECT unnest(ids) AS finding_id FROM m16.finding_pick WHERE b = turn"
LOOP() { echo "DO \$\$ BEGIN FOR turn IN 0..199 LOOP $1 COMMIT; END LOOP; END \$\$;"; }
sql "$(LOOP "PERFORM count(*) FROM m16.core_finding c WHERE c.id IN ($B);")" >/dev/null
echo "each finding is looked at against the exceptions and the mute rules in effect; these 100,000 are already covered, so nothing is written:"
timed "  the exceptions whose scope is a condition" "$(LOOP "$(COVER "$B")")"
timed "  the mute rules" "$(LOOP "$(MATCH "$B")")"
timed "  the mute rules, without the look at whether the weakness is known to be exploited" "$(LOOP "$(MATCH "$B" plain)")"
timed "  the disposition worked out again" "$(LOOP "$(DISPOSE "$BF")")"
timed "  all three" "$(LOOP "$(COVER "$B") $(MATCH "$B") $(DISPOSE "$BF")")"
ALL="(SELECT unnest(ids) FROM m16.finding_pick)"
sql "DELETE FROM m16.exception_coverage v USING m16.exception_request r WHERE r.id = v.request_id AND r.scope_kind <> 'finding' AND v.finding_id IN $ALL;
     DELETE FROM m16.mute_match WHERE finding_id IN $ALL;
     UPDATE m16.core_finding SET disposition = 'none', disposition_ref = NULL, rate_effect = NULL, score_effect = NULL, residual_risk = NULL WHERE id IN $ALL AND disposition <> 'none';
     TRUNCATE m16.outbox, m16.outbox_delivery;" >/dev/null
c0=$(one "SELECT count(*) FROM m16.exception_coverage"); m0=$(one "SELECT count(*) FROM m16.mute_match")
echo "the same 100,000 as if nothing covered them yet (their coverage by condition, their matches and their disposition taken away first):"
timed "  all three" "$(LOOP "$(COVER "$B") $(MATCH "$B") $(DISPOSE "$BF")")"
echo "   rows of coverage added: $(( $(one "SELECT count(*) FROM m16.exception_coverage") - c0 )); matches added: $(( $(one "SELECT count(*) FROM m16.mute_match") - m0 )); findings written, an event each: $(events)"
sql "TRUNCATE m16.outbox, m16.outbox_delivery;" >/dev/null
fi

if part 4; then
echo "== 4. a mute rule applied; a weakness becomes known to be exploited"
ZS="(SELECT zone_id FROM m16.zone_under WHERE under_n = 55)"
FITS="c.zone_id IN $ZS AND c.state = 'open' AND c.severity <> 'critical'"
echo "a new rule: a zone and the ten under it, high and below"
plain_ms "  what it would match, counted for the preview: $(one "SELECT count(*) FROM m16.core_finding c WHERE $FITS AND $KNOWN")" "SELECT count(*) FROM m16.core_finding c WHERE $FITS AND $KNOWN;"
plain_ms "  the same without the look at the weakness: $(one "SELECT count(*) FROM m16.core_finding c WHERE $FITS")" "SELECT count(*) FROM m16.core_finding c WHERE $FITS;"
RULE=$(one "INSERT INTO m16.mute_rule (n, zone_id, max_severity_rank) VALUES (9001, (SELECT id FROM m16.zone WHERE n = 55), 2) RETURNING id" | head -1)
timed "  applied, a zone a transaction: a match each, the dispositions, the events" "DO \$\$ DECLARE picked uuid[]; zone_one uuid; zone_list uuid[] := ARRAY(SELECT zone_id FROM m16.zone_under WHERE under_n = 55 ORDER BY zone_n); BEGIN FOREACH zone_one IN ARRAY zone_list LOOP
    WITH ins AS (INSERT INTO m16.mute_match (mute_rule_id, finding_id, zone_id)
                 SELECT '$RULE', c.id, c.zone_id FROM m16.core_finding c
                 WHERE c.zone_id = zone_one AND c.state = 'open' AND c.severity <> 'critical' AND $KNOWN
                 RETURNING finding_id)
    SELECT array_agg(finding_id) INTO picked FROM ins;
    CONTINUE WHEN picked IS NULL;
    $(DISPOSE "SELECT unnest(picked) AS finding_id")
    COMMIT;
  END LOOP; END \$\$;"
echo "   matches: $(one "SELECT count(*) FROM m16.mute_match WHERE mute_rule_id = '$RULE'"); findings written, an event each: $(events) (the rest were muted by an earlier rule or are under an exception)"
sql "TRUNCATE m16.outbox, m16.outbox_delivery;" >/dev/null
# The same for the next zone and the ten under it, written as "the next 5,000 findings the rule does not match yet".
# The planner expects to meet 5,000 such rows soon wherever it starts and reads the table from its beginning each turn.
ZS2="(SELECT zone_id FROM m16.zone_under WHERE under_n = 56)"
RULE2=$(one "INSERT INTO m16.mute_rule (n, zone_id, max_severity_rank) VALUES (9002, (SELECT id FROM m16.zone WHERE n = 56), 2) RETURNING id" | head -1)
timed "  another rule of the same size, applied as 'the next 5,000 not matched yet' each turn" "DO \$\$ DECLARE picked uuid[]; BEGIN LOOP
    WITH ins AS (INSERT INTO m16.mute_match (mute_rule_id, finding_id, zone_id)
                 SELECT '$RULE2', c.id, c.zone_id FROM m16.core_finding c
                 WHERE c.zone_id IN $ZS2 AND c.state = 'open' AND c.severity <> 'critical' AND $KNOWN
                   AND NOT EXISTS (SELECT 1 FROM m16.mute_match x WHERE x.mute_rule_id = '$RULE2' AND x.finding_id = c.id AND x.ended_at IS NULL)
                 LIMIT 5000 RETURNING finding_id)
    SELECT array_agg(finding_id) INTO picked FROM ins;
    EXIT WHEN picked IS NULL;
    $(DISPOSE "SELECT unnest(picked) AS finding_id")
    COMMIT;
  END LOOP; END \$\$;"
echo "   matches: $(one "SELECT count(*) FROM m16.mute_match WHERE mute_rule_id = '$RULE2'")"
sql "TRUNCATE m16.outbox, m16.outbox_delivery;" >/dev/null
KW=$(one "SELECT c.subject_id FROM m16.core_finding c WHERE c.state = 'open' AND c.disposition = 'muted' GROUP BY 1 ORDER BY count(*) DESC, 1 LIMIT 1")
OF_KW="c.subject_kind = 'weakness' AND c.subject_id = '$KW' AND c.state = 'open'"
echo "the weakness with the most muted findings: $(one "SELECT count(*) FROM m16.core_finding c WHERE $OF_KW") open findings, $(one "SELECT count(*) FROM m16.core_finding c WHERE $OF_KW AND c.disposition = 'muted'") of them muted, $(one "SELECT count(*) FROM m16.mute_match mm JOIN m16.core_finding c ON c.id = mm.finding_id WHERE $OF_KW AND mm.ended_at IS NULL") matches"
sql "UPDATE m16.weakness SET known_exploited = true WHERE id = '$KW';" >/dev/null
timed "  it becomes known to be exploited: matches ended, dispositions, events, one transaction" "BEGIN; CREATE TEMP TABLE let_go ON COMMIT DROP AS SELECT DISTINCT mm.finding_id FROM m16.mute_match mm JOIN m16.core_finding c ON c.id = mm.finding_id WHERE $OF_KW AND mm.ended_at IS NULL; UPDATE m16.mute_match mm SET ended_at = now() FROM let_go l WHERE mm.finding_id = l.finding_id AND mm.ended_at IS NULL; $(DISPOSE "SELECT finding_id FROM let_go") COMMIT;"
echo "   findings written: $(events); still muted: $(one "SELECT count(*) FROM m16.core_finding c WHERE $OF_KW AND c.disposition = 'muted'")"
sql "TRUNCATE m16.outbox, m16.outbox_delivery; UPDATE m16.weakness SET known_exploited = false WHERE id = '$KW';" >/dev/null
PASS() { # PASS <statements for the findings in picked>: the open findings of the weakness, 5,000 a transaction
  echo "DO \$\$ DECLARE picked uuid[]; after_id uuid := '00000000-0000-0000-0000-000000000000'; BEGIN LOOP
      SELECT array_agg(t.id ORDER BY t.id) INTO picked FROM (SELECT c.id FROM m16.core_finding c WHERE $OF_KW AND c.id > after_id ORDER BY c.id LIMIT 5000) t;
      EXIT WHEN picked IS NULL;
      after_id := picked[array_upper(picked, 1)];
      $1
      COMMIT;
    END LOOP; END \$\$;"
}
timed "  it leaves the list: its open findings pass the mute rules again, 5,000 a transaction" "$(PASS "$(MATCH "SELECT unnest(picked)") $(DISPOSE "SELECT unnest(picked) AS finding_id")")"
echo "   findings written: $(events); muted again: $(one "SELECT count(*) FROM m16.core_finding c WHERE $OF_KW AND c.disposition = 'muted'")"
sql "TRUNCATE m16.outbox, m16.outbox_delivery; UPDATE m16.weakness SET known_exploited = true WHERE id = '$KW';" >/dev/null
timed "  known to be exploited again, this time 5,000 findings a transaction" "$(PASS "UPDATE m16.mute_match mm SET ended_at = now() WHERE mm.finding_id = ANY (picked) AND mm.ended_at IS NULL; $(DISPOSE "SELECT unnest(picked) AS finding_id")")"
echo "   findings written: $(events)"
sql "UPDATE m16.weakness SET known_exploited = false WHERE id = '$KW'; TRUNCATE m16.outbox, m16.outbox_delivery; VACUUM (ANALYZE) m16.core_finding; VACUUM (ANALYZE) m16.mute_match; VACUUM (ANALYZE) m16.exception_coverage;" >/dev/null
fi

if part 5; then
echo "== 5. reading"
SHOWN="c.id, c.kind, c.severity, c.reported_severity, s.score, c.disposition, c.disposition_ref, c.score_effect, c.residual_risk"
FINDINGS="SELECT $SHOWN FROM m16.core_finding c JOIN m16.weakness_score s ON s.weakness_id = c.subject_id WHERE c.state = 'open' AND c.asset_id ="
head4 "what a finding counts as"
row "  the open findings of one asset with their score and disposition" "$FINDINGS (SELECT ids[1] FROM m16.asset_pick WHERE b = :b) ORDER BY s.score DESC, c.id;"
row "  the same for 100 findings by identifier" "SELECT $SHOWN, c.zone_id FROM unnest((SELECT ids[1:100] FROM m16.finding_pick WHERE b = :fb)) i(id) JOIN m16.core_finding c ON c.id = i.id JOIN m16.weakness_score s ON s.weakness_id = c.subject_id;"
BIGR=$(one "SELECT request_id FROM m16.exception_coverage WHERE ended_at IS NULL GROUP BY 1 ORDER BY count(*) DESC, 1 LIMIT 1")
head4 "the findings of the exception that covers the most ($(one "SELECT count(*) FROM m16.exception_coverage WHERE request_id = '$BIGR' AND ended_at IS NULL"))"
row "  the first 50, the most severe first" "SELECT c.id, c.severity, c.zone_id, v.is_after_approval FROM m16.exception_coverage v JOIN m16.core_finding c ON c.id = v.finding_id WHERE v.request_id = '$BIGR' AND v.ended_at IS NULL ORDER BY $(RANK c.severity), c.id LIMIT 51;"
fi
