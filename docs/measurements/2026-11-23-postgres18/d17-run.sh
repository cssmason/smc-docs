#!/usr/bin/env bash
# D17 (FEAT-0029): the score and the severity of findings, on the data of D16. The score of a vulnerability finding
# follows from its weakness alone, so it is kept once for each weakness (20,000 rows); a finding only carries its
# severity, in the shared table of core. What it costs to work the scores out, to give every open finding its severity
# for the first time, to change the level of the most common weakness (94,000 open findings, with an event for each),
# to score a batch of findings just opened, and to read the score of findings by their identifiers.
# PARTS="3 4" runs only those parts. Every part but the last writes; each line of them ran once.
set -euo pipefail
cd "$(dirname "$0")"; . ./lib.sh; mkdir -p gen
# FF=85 builds the shared table of findings with pages filled to 85 %, so that an update can stay on its page.
[ "${SKIP_SETUP:-0}" = 1 ] || psqlf d17-setup.sql "-v ff=${FF:-100}" >/dev/null 2>&1
echo "-- pages of the shared table of findings filled to ${FF:-100} %: $(. ./lib.sh; psqlm "-At -c \"SELECT pg_size_pretty(pg_table_size('m16.core_finding')) || ' table, ' || pg_size_pretty(pg_indexes_size('m16.core_finding')) || ' indexes'\"")"
part() { case " ${PARTS:-1 2 3 4 5} " in *" $1 "*) return 0 ;; *) return 1 ;; esac; }
one() { psqlm "-At -c \"$1\""; }
sql() { printf 'SET client_min_messages = warning;\n%s\n' "$1" > "$STAGE/run.sql"; chmod a+r "$STAGE/run.sql"; psqlm "-At -f $STAGE/run.sql" | grep -v -e '^SET$' -e '^DO$' -e '^COMMIT$' || true; }
lsn() { one "SELECT pg_current_wal_lsn()"; }
timed() { # timed <label> <sql>: one run, wall time and WAL written
  local a b t0 t1; a=$(lsn); t0=$(date +%s.%N); sql "$2" >/dev/null; t1=$(date +%s.%N); b=$(lsn)
  printf '%-84s %8.0f ms %10s WAL\n' "$1" "$(echo "($t1 - $t0) * 1000" | bc -l)" "$(one "SELECT pg_size_pretty(pg_wal_lsn_diff('$b', '$a'))")"
}
SEV="(ARRAY['critical', 'high', 'medium', 'low'])"
# the formula of the draft: the severity rating gives up to 60 points (the reported level stands in when there is no
# rating), exploitation up to 40 (all 40 when known to be exploited, else the percentile of the probability up to 25
# and 10 for a public exploit); 85 and up is critical, 65 high, 40 medium; known to be exploited is at least high
SCORES="WITH s AS (
    SELECT w.id, coalesce(w.cvss_base, (ARRAY[9.5, 8.0, 5.5, 2.0])[w.severity_rank]) * 6 AS rating_part,
           CASE WHEN w.known_exploited THEN 40 ELSE coalesce(w.epss_percentile, 0) * 25 + CASE WHEN w.exploit_available THEN 10 ELSE 0 END END AS exploitation_part,
           w.known_exploited, w.intel_updated_at
    FROM m16.weakness w),
  r AS (SELECT s.*, round(rating_part + exploitation_part)::smallint AS score FROM s)
  INSERT INTO m16.weakness_score AS t (weakness_id, score, severity_rank, factors, formula_number, intel_updated_at)
  SELECT id, score,
         LEAST(CASE WHEN score >= 85 THEN 1 WHEN score >= 65 THEN 2 WHEN score >= 40 THEN 3 ELSE 4 END, CASE WHEN known_exploited THEN 2 ELSE 4 END),
         jsonb_build_object('rating', round(rating_part, 1), 'exploitation', round(exploitation_part, 1), 'knownExploited', known_exploited), 1, intel_updated_at
  FROM r
  ON CONFLICT (weakness_id) DO UPDATE
    SET score = EXCLUDED.score, severity_rank = EXCLUDED.severity_rank, factors = EXCLUDED.factors, intel_updated_at = EXCLUDED.intel_updated_at,
        computed_at = now(), updated_at = now(), version = t.version + 1
    WHERE (t.score, t.severity_rank, t.factors) IS DISTINCT FROM (EXCLUDED.score, EXCLUDED.severity_rank, EXCLUDED.factors);"
# give the open findings of some weaknesses the severity of their weakness, and tell the subscribers of each finding whose
# level is not the one it showed before (the reported one while it had none)
apply() { # apply <condition on the weakness w>
  echo "WITH u AS (
      UPDATE m16.core_finding c SET severity = $SEV[s.severity_rank], updated_at = now(), version = c.version + 1
      FROM m16.weakness w JOIN m16.weakness_score s ON s.weakness_id = w.id
      WHERE $1 AND c.subject_kind = 'weakness' AND c.subject_id = w.id AND c.state = 'open'
        AND c.severity IS DISTINCT FROM $SEV[s.severity_rank]
      RETURNING c.id, c.zone_id, c.version, new.severity AS severity, coalesce(old.severity, c.reported_severity) AS shown_before),
    e AS (
      INSERT INTO m16.outbox (name, entity_kind, entity_id, entity_version, payload)
      SELECT 'smc.core.finding-severity-changed', 'finding', id, version,
             jsonb_build_object('kind', 'vulnerability', 'zoneId', zone_id, 'severity', severity, 'previousSeverity', shown_before)
      FROM u WHERE severity IS DISTINCT FROM shown_before
      RETURNING id)
    INSERT INTO m16.outbox_delivery (event_id, subscriber) SELECT e.id, x.s FROM e CROSS JOIN (VALUES ('workflow'), ('vuln')) x(s);"
}

if part 1; then
echo "== 1. the scores of 20,000 weaknesses"
timed "worked out and stored for the first time, one statement" "$SCORES"
timed "worked out again with nothing changed: no row written" "$SCORES"
sql "UPDATE m16.weakness SET epss_percentile = LEAST(1, epss_percentile + 0.05) WHERE n % 10 < 7;" >/dev/null
timed "after the probability of 70 % of them moved by five points of percentile" "$SCORES"
echo "   rows rewritten by that: $(one "SELECT count(*) FROM m16.weakness_score WHERE version > 0") of 20,000"
echo "   weaknesses by level: $(one "SELECT string_agg(severity_rank || ': ' || c, ', ' ORDER BY severity_rank) FROM (SELECT severity_rank, count(*) c FROM m16.weakness_score GROUP BY 1) t")"
fi

if part 2; then
echo "== 2. every open finding gets its severity for the first time ($(one "SELECT count(*) FROM m16.core_finding WHERE state = 'open'") open findings), 500 weaknesses a transaction"
timed "the pass, with an event for each finding whose level is not the reported one" "DO \$\$ DECLARE lo int := 0; BEGIN WHILE lo < 20000 LOOP $(apply "w.n >= lo AND w.n < lo + 500") COMMIT; lo := lo + 500; END LOOP; END \$\$;"
echo "   findings with a severity: $(one "SELECT count(*) FROM m16.core_finding WHERE severity IS NOT NULL"); events: $(one "SELECT count(*) FROM m16.outbox"); rows of delivery: $(one "SELECT count(*) FROM m16.outbox_delivery")"
echo "   open findings by level: $(one "SELECT string_agg(severity || ': ' || c, ', ' ORDER BY severity) FROM (SELECT severity, count(*) c FROM m16.core_finding WHERE state = 'open' GROUP BY 1) t")"
timed "the same pass again: nothing to write" "DO \$\$ DECLARE lo int := 0; BEGIN WHILE lo < 20000 LOOP $(apply "w.n >= lo AND w.n < lo + 500") COMMIT; lo := lo + 500; END LOOP; END \$\$;"
sql "VACUUM (ANALYZE) m16.core_finding; VACUUM (ANALYZE) m16.outbox; VACUUM (ANALYZE) m16.outbox_delivery;" >/dev/null
fi

if part 3; then
echo "== 3. the most common weakness changes level ($(one "SELECT count(*) FROM m16.core_finding c JOIN m16.weakness w ON w.id = c.subject_id WHERE w.n = 0 AND c.state = 'open'") open findings)"
flip() { echo "UPDATE m16.weakness_score s SET severity_rank = CASE s.severity_rank WHEN 1 THEN 2 ELSE s.severity_rank - 1 END, version = s.version + 1 FROM m16.weakness w WHERE w.id = s.weakness_id AND w.n = 0;"; }
before=$(one "SELECT count(*) FROM m16.outbox")
timed "its findings take the new severity, one transaction, an event for each" "BEGIN; $(flip) $(apply "w.n = 0") COMMIT;"
echo "   events written: $(( $(one "SELECT count(*) FROM m16.outbox") - before ))"
timed "and once more (another level)" "BEGIN; $(flip) $(apply "w.n = 0") COMMIT;"
timed "once more, without writing the events" "BEGIN; $(flip) UPDATE m16.core_finding c SET severity = $SEV[s.severity_rank], updated_at = now(), version = c.version + 1 FROM m16.weakness w JOIN m16.weakness_score s ON s.weakness_id = w.id WHERE w.n = 0 AND c.subject_kind = 'weakness' AND c.subject_id = w.id AND c.state = 'open' AND c.severity IS DISTINCT FROM $SEV[s.severity_rank]; COMMIT;"
timed "a weakness with few findings changes level (n = 5000)" "BEGIN; UPDATE m16.weakness_score s SET severity_rank = CASE s.severity_rank WHEN 1 THEN 2 ELSE s.severity_rank - 1 END FROM m16.weakness w WHERE w.id = s.weakness_id AND w.n = 5000; $(apply "w.n = 5000") COMMIT;"
fi

if part 4; then
echo "== 4. findings just opened are given a severity, 1,000 at a time by their identifiers"
sql "UPDATE m16.core_finding c SET severity = NULL FROM m16.new_batch b WHERE c.id = ANY (b.ids);" >/dev/null
sql "VACUUM (ANALYZE) m16.core_finding;" >/dev/null
BATCH="WITH u AS (
    UPDATE m16.core_finding c SET severity = $SEV[s.severity_rank], updated_at = now(), version = c.version + 1
    FROM m16.weakness_score s
    WHERE c.id = ANY ((SELECT ids FROM m16.new_batch WHERE b = i)::uuid[]) AND s.weakness_id = c.subject_id AND c.state = 'open' AND c.severity IS NULL
    RETURNING c.id, c.zone_id, c.version, c.severity, c.reported_severity),
  e AS (
    INSERT INTO m16.outbox (name, entity_kind, entity_id, entity_version, payload)
    SELECT 'smc.core.finding-severity-changed', 'finding', id, version, jsonb_build_object('kind', 'vulnerability', 'zoneId', zone_id, 'severity', severity, 'previousSeverity', reported_severity)
    FROM u WHERE severity IS DISTINCT FROM reported_severity RETURNING id)
  INSERT INTO m16.outbox_delivery (event_id, subscriber) SELECT e.id, x.s FROM e CROSS JOIN (VALUES ('workflow'), ('vuln')) x(s);"
timed "100 batches, a transaction each (100,000 findings)" "DO \$\$ BEGIN FOR i IN 0..99 LOOP $BATCH COMMIT; END LOOP; END \$\$;"
echo "   of 100,000, given a severity: $(one "SELECT count(*) FROM m16.core_finding c, m16.new_batch b WHERE c.id = ANY (b.ids) AND c.severity IS NOT NULL")"
fi

if part 5; then
echo "== 5. reading the score of findings (the caller's scope applies to the finding; the score is that of its weakness)"
mk() { { printf '\\set b random(0, 99)\nBEGIN;\nSET LOCAL ROLE m16_module;\n'
         printf "SELECT set_config('app.zones', (SELECT zones FROM m16.scope_set WHERE n = %s), true);\n" "$2"
         printf '%s\nCOMMIT;\n' "$3"; } > "gen/$1.sql"; }
cell() { bench "gen/$1.sql" 1 "${SECS:-3}" | sed 's/.* tps, //; s/ ms//'; }
row() { local out="" n; for n in 1 20 100 1000; do mk "d17-cell" "$n" "$2"; out="$out $(printf '%9s' "$(cell d17-cell)")"; done; printf '%-62s%s\n' "$1" "$out"; }
printf '%-62s %9s %9s %9s %9s\n' "(ms per transaction)" "1 zone" "20" "100" "1,000"
row "  one finding with the factors of its score" "SELECT c.id, c.severity, s.score, s.factors, s.formula_number, s.computed_at FROM m16.core_finding c JOIN m16.weakness_score s ON s.weakness_id = c.subject_id WHERE c.id = (SELECT ids[1] FROM m16.new_batch WHERE b = :b);"
row "  the scores of 50 findings of a page, by their identifiers" "SELECT c.id, c.severity, s.score FROM unnest((SELECT ids[1:50] FROM m16.new_batch WHERE b = :b)) i(id) CROSS JOIN LATERAL (SELECT c.id, c.severity, c.subject_id FROM m16.core_finding c WHERE c.id = i.id OFFSET 0) c JOIN m16.weakness_score s ON s.weakness_id = c.subject_id;"
row "  the scores of 100 findings, by their identifiers" "SELECT c.id, c.severity, s.score FROM unnest((SELECT ids[1:100] FROM m16.new_batch WHERE b = :b)) i(id) CROSS JOIN LATERAL (SELECT c.id, c.severity, c.subject_id FROM m16.core_finding c WHERE c.id = i.id OFFSET 0) c JOIN m16.weakness_score s ON s.weakness_id = c.subject_id;"
fi
