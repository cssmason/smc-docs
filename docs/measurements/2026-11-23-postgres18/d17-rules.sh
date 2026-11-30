#!/usr/bin/env bash
# D17, the design the draft of FEAT-0029 ends up with. core keeps, for each subject of findings (here a weakness), the
# severity its findings have for each level a scanner can report: one row a subject with four values, written by
# scoring alone. A finding is given its severity from that row when core registers it, so a new finding needs no second
# write; when the row of a subject changes, core brings the open findings of that subject in line and tells the
# subscribers of every finding whose stored severity changed (the first time it is set counts).
# (Four rows a subject, one for each reported level, were tried first: the daily comparison then reads the findings of
# every subject four times over. That version of the script and its output were not kept.)
# What it costs: to write the rows, to give every open finding its severity for the first time (an event for each),
# to change the level of the most common weakness in one transaction and in transactions of 10,000 findings, to register
# new findings with and without the lookup, and to walk every open finding once a day by its identifier.
# The shared table of findings is built with pages filled to 85 % (see d17-more.sh for why).
# PARTS="3 4" runs only those parts. Every line writes and ran once.
set -euo pipefail
cd "$(dirname "$0")"; . ./lib.sh; mkdir -p gen
part() { case " ${PARTS:-1 2 3 4 5} " in *" $1 "*) return 0 ;; *) return 1 ;; esac; }
one() { psqlm "-At -c \"$1\""; }
sql() { # stops the script when the statement fails, so that no line is printed for work that was not done
  local out; printf 'SET client_min_messages = warning;\n%s\n' "$1" > "$STAGE/run.sql"; chmod a+r "$STAGE/run.sql"
  out=$(psqlm "-At -f $STAGE/run.sql") || { echo "a statement failed: see the error above" >&2; exit 1; }
  printf '%s\n' "$out" | grep -v -e '^SET$' -e '^DO$' -e '^COMMIT$' -e '^BEGIN$' -e '^$' || true
}
lsn() { one "SELECT pg_current_wal_lsn()"; }
timed() { # timed <label> <sql>: one run, wall time and WAL written
  local a b t0 t1; a=$(lsn); t0=$(date +%s.%N); sql "$2" >/dev/null; t1=$(date +%s.%N); b=$(lsn)
  printf '%-88s %8.0f ms %10s WAL\n' "$1" "$(echo "($t1 - $t0) * 1000" | bc -l)" "$(one "SELECT pg_size_pretty(pg_wal_lsn_diff('$b', '$a'))")"
}
SEV="(ARRAY['critical', 'high', 'medium', 'low'])"
LEVEL() { echo "CASE WHEN $1 >= 85 THEN 1 WHEN $1 >= 65 THEN 2 WHEN $1 >= 40 THEN 3 ELSE 4 END"; }
# the scores of the weaknesses, as d17-run.sh works them out (the formula of the draft)
SCORES="WITH s AS (
    SELECT w.id, coalesce(w.cvss_base, (ARRAY[9.5, 8.0, 5.5, 2.0])[w.severity_rank]) * 6 AS rating_part,
           CASE WHEN w.known_exploited THEN 40 ELSE coalesce(w.epss_percentile, 0) * 25 + CASE WHEN w.exploit_available THEN 10 ELSE 0 END END AS exploitation_part,
           w.known_exploited, w.intel_updated_at
    FROM m16.weakness w),
  r AS (SELECT s.*, round(rating_part + exploitation_part)::smallint AS score FROM s)
  INSERT INTO m16.weakness_score AS t (weakness_id, score, severity_rank, factors, formula_number, intel_updated_at)
  SELECT id, score, LEAST($(LEVEL score), CASE WHEN known_exploited THEN 2 ELSE 4 END),
         jsonb_build_object('rating', round(rating_part, 1), 'exploitation', round(exploitation_part, 1), 'knownExploited', known_exploited), 1, intel_updated_at
  FROM r
  ON CONFLICT (weakness_id) DO UPDATE
    SET score = EXCLUDED.score, severity_rank = EXCLUDED.severity_rank, factors = EXCLUDED.factors, intel_updated_at = EXCLUDED.intel_updated_at,
        computed_at = now(), updated_at = now(), version = t.version + 1
    WHERE (t.score, t.severity_rank, t.factors) IS DISTINCT FROM (EXCLUDED.score, EXCLUDED.severity_rank, EXCLUDED.factors);"
# the row core keeps for a subject: the severity of its findings when the scanner reported critical, high, medium, low.
# For a weakness with a rating all four are the same; without one the reported level stands in for the rating.
ON() { echo "$SEV[CASE WHEN w.cvss_base IS NOT NULL THEN s.severity_rank ELSE LEAST($(LEVEL "round($1 * 6 + (s.factors->>'exploitation')::numeric)"), CASE WHEN w.known_exploited THEN 2 ELSE 4 END) END]"; }
RULES="INSERT INTO m16.subject_severity AS t (finding_kind, subject_id, on_critical, on_high, on_medium, on_low)
  SELECT 'vulnerability', w.id, $(ON 9.5), $(ON 8.0), $(ON 5.5), $(ON 2.0)
  FROM m16.weakness w JOIN m16.weakness_score s ON s.weakness_id = w.id
  ON CONFLICT (finding_kind, subject_id) DO UPDATE
    SET on_critical = EXCLUDED.on_critical, on_high = EXCLUDED.on_high, on_medium = EXCLUDED.on_medium, on_low = EXCLUDED.on_low, updated_at = now()
    WHERE (t.on_critical, t.on_high, t.on_medium, t.on_low) IS DISTINCT FROM (EXCLUDED.on_critical, EXCLUDED.on_high, EXCLUDED.on_medium, EXCLUDED.on_low);"
# the severity the row $1 gives the finding $2
GIVEN() { echo "CASE $2.reported_severity WHEN 'critical' THEN $1.on_critical WHEN 'high' THEN $1.on_high WHEN 'medium' THEN $1.on_medium WHEN 'low' THEN $1.on_low END"; }
# another level for every value of a row, to make a subject change level
NEXT() { echo "CASE $1 WHEN 'critical' THEN 'high' WHEN 'high' THEN 'medium' ELSE 'critical' END"; }
MOVE="on_critical = $(NEXT on_critical), on_high = $(NEXT on_high), on_medium = $(NEXT on_medium), on_low = $(NEXT on_low), updated_at = now()"
# bring the open findings of some subjects in line with the rows, and tell the subscribers of each finding whose stored
# severity changed
apply() { # apply <condition on the finding c> [limit]
  local pick="c.subject_kind = 'weakness' AND c.state = 'open' AND $1 AND c.severity IS DISTINCT FROM $(GIVEN t c)"
  echo "WITH todo AS (
      SELECT c.id, $(GIVEN t c) AS severity FROM m16.core_finding c
      JOIN m16.subject_severity t ON t.finding_kind = c.kind AND t.subject_id = c.subject_id
      WHERE $pick ${2:+LIMIT $2}),
    u AS (
      UPDATE m16.core_finding c SET severity = todo.severity, updated_at = now(), version = c.version + 1
      FROM todo WHERE c.id = todo.id
      RETURNING c.id, c.zone_id, c.version, new.severity AS severity, coalesce(old.severity, c.reported_severity) AS shown_before),
    e AS (
      INSERT INTO m16.outbox (name, entity_kind, entity_id, entity_version, payload)
      SELECT 'smc.core.finding-severity-changed', 'finding', id, version,
             jsonb_build_object('kind', 'vulnerability', 'zoneId', zone_id, 'severity', severity, 'previousSeverity', shown_before)
      FROM u RETURNING id)
    INSERT INTO m16.outbox_delivery (event_id, subscriber) SELECT e.id, x.s FROM e CROSS JOIN (VALUES ('workflow'), ('vuln')) x(s);"
}

if [ "${SKIP_SETUP:-0}" != 1 ]; then
  psqlf d17-setup.sql "-v ff=85" >/dev/null 2>&1
  sql "$SCORES" >/dev/null
  sql "SET ROLE m16_owner;
       DROP TABLE IF EXISTS m16.subject_severity, m16.new_rows;
       CREATE TABLE m16.subject_severity (
         finding_kind text NOT NULL, subject_id uuid,
         on_critical text NOT NULL, on_high text NOT NULL, on_medium text NOT NULL, on_low text NOT NULL,
         updated_at timestamptz NOT NULL DEFAULT now(),
         CONSTRAINT subject_severity_key UNIQUE NULLS NOT DISTINCT (finding_kind, subject_id));
       -- 100,000 findings a scan would register for the first time: the subjects, zones and assets of existing ones
       CREATE TABLE m16.new_rows AS
         SELECT (row_number() OVER (ORDER BY c.dedup_key) - 1) / 1000 AS b, uuidv7() AS id, 'n-' || c.dedup_key AS dedup_key, c.title, c.zone_id, c.asset_id,
                c.subject_id, c.data_source_id, c.reported_severity, c.first_seen_at
         FROM m16.core_finding c JOIN m16.new_batch nb ON c.id = ANY (nb.ids);
       CREATE INDEX new_rows_b ON m16.new_rows (b);
       GRANT SELECT, INSERT, UPDATE, DELETE ON ALL TABLES IN SCHEMA m16 TO m16_module; RESET ROLE; ANALYZE m16.new_rows;" >/dev/null
fi
echo "-- shared table of findings, pages filled to 85 %: $(one "SELECT pg_size_pretty(pg_table_size('m16.core_finding')) || ' table, ' || pg_size_pretty(pg_indexes_size('m16.core_finding')) || ' indexes'")"

if part 1; then
echo "== 1. the severities of the findings of 20,000 weaknesses, a row a weakness"
timed "written for the first time, one statement" "$RULES"
timed "written again with nothing changed: no row written" "$RULES"
sql "VACUUM (ANALYZE) m16.subject_severity;" >/dev/null
echo "   rows: $(one "SELECT count(*) FROM m16.subject_severity"), $(one "SELECT pg_size_pretty(pg_total_relation_size('m16.subject_severity'))") with its index; weaknesses whose four values are not all the same: $(one "SELECT count(*) FROM m16.subject_severity WHERE NOT (on_critical = on_high AND on_high = on_medium AND on_medium = on_low)")"
fi

if part 2; then
echo "== 2. every open finding gets its severity for the first time ($(one "SELECT count(*) FROM m16.core_finding WHERE state = 'open'") open findings), 500 weaknesses a transaction"
PASS="DO \$\$ DECLARE lo int := 0; BEGIN WHILE lo < 20000 LOOP $(apply "c.subject_id IN (SELECT id FROM m16.weakness WHERE n >= lo AND n < lo + 500)") COMMIT; lo := lo + 500; END LOOP; END \$\$;"
timed "the pass, with an event for every finding" "$PASS"
echo "   findings with a severity: $(one "SELECT count(*) FROM m16.core_finding WHERE severity IS NOT NULL"); events: $(one "SELECT count(*) FROM m16.outbox"); rows of delivery: $(one "SELECT count(*) FROM m16.outbox_delivery")"
echo "   of them, findings that show another level than the scanner reported: $(one "SELECT count(*) FROM m16.core_finding WHERE state = 'open' AND severity <> reported_severity")"
timed "the same pass again: nothing to write" "$PASS"
sql "VACUUM (ANALYZE) m16.core_finding; VACUUM (ANALYZE) m16.outbox; VACUUM (ANALYZE) m16.outbox_delivery;" >/dev/null
fi

if part 3; then
N0="(SELECT id FROM m16.weakness WHERE n = 0)"
echo "== 3. the most common weakness changes level ($(one "SELECT count(*) FROM m16.core_finding c WHERE c.subject_id = $N0 AND c.state = 'open'") open findings)"
flip() { echo "UPDATE m16.subject_severity SET $MOVE WHERE subject_id = $N0;"; }
timed "one transaction: its row, its findings, an event for each" "BEGIN; $(flip) $(apply "c.subject_id = $N0") COMMIT;"
timed "once more (another level)" "BEGIN; $(flip) $(apply "c.subject_id = $N0") COMMIT;"
sql "$(flip)" >/dev/null
timed "in transactions of 10,000 findings, until none is left" "DO \$\$ DECLARE written bigint; BEGIN LOOP $(apply "c.subject_id = $N0" 10000) GET DIAGNOSTICS written = ROW_COUNT; COMMIT; EXIT WHEN written = 0; END LOOP; END \$\$;"
echo "   its findings not in line afterwards: $(one "SELECT count(*) FROM m16.core_finding c JOIN m16.subject_severity t ON t.subject_id = c.subject_id WHERE c.subject_id = $N0 AND c.state = 'open' AND c.severity IS DISTINCT FROM $(GIVEN t c)")"
sql "VACUUM (ANALYZE) m16.core_finding;" >/dev/null
fi

if part 4; then
echo "== 4. registering 100,000 new findings, 1,000 a transaction, a 'finding opened' event for each"
OPENED="e AS (
      INSERT INTO m16.outbox (name, entity_kind, entity_id, entity_version, payload)
      SELECT 'smc.core.finding-opened', 'finding', id, 1, jsonb_build_object('kind', 'vulnerability', 'zoneId', zone_id, 'subjectKind', 'weakness', 'subjectId', subject_id, 'reportedSeverity', reported_severity)
      FROM ins RETURNING id)
    INSERT INTO m16.outbox_delivery (event_id, subscriber) SELECT e.id, x.s FROM e CROSS JOIN (VALUES ('workflow'), ('vuln')) x(s);"
COLS="id, kind, dedup_key, title, zone_id, asset_id, subject_kind, subject_id, data_source_id, state, reported_severity, severity, first_seen_at, opened_at, last_seen_at"
ins() { # ins <expression for the severity> <joins>
  echo "WITH ins AS (
      INSERT INTO m16.core_finding ($COLS)
      SELECT n.id, 'vulnerability', n.dedup_key, n.title, n.zone_id, n.asset_id, 'weakness', n.subject_id, n.data_source_id, 'open', n.reported_severity, $1, n.first_seen_at, now(), now()
      FROM m16.new_rows n $2 WHERE n.b = i
      RETURNING id, zone_id, subject_id, reported_severity),
    $OPENED"
}
LOOKUP="LEFT JOIN m16.subject_severity t ON t.finding_kind = 'vulnerability' AND t.subject_id = n.subject_id
        LEFT JOIN m16.subject_severity d ON d.finding_kind = 'vulnerability' AND d.subject_id IS NULL"
SECOND="WITH u AS (
      UPDATE m16.core_finding c SET severity = $(GIVEN t n), updated_at = now(), version = c.version + 1
      FROM m16.new_rows n JOIN m16.subject_severity t ON t.finding_kind = 'vulnerability' AND t.subject_id = n.subject_id
      WHERE n.b = i AND c.id = n.id AND c.severity IS NULL
      RETURNING c.id, c.zone_id, c.version, c.severity, c.reported_severity),
    e AS (
      INSERT INTO m16.outbox (name, entity_kind, entity_id, entity_version, payload)
      SELECT 'smc.core.finding-severity-changed', 'finding', id, version, jsonb_build_object('kind', 'vulnerability', 'zoneId', zone_id, 'severity', severity, 'previousSeverity', reported_severity)
      FROM u RETURNING id)
    INSERT INTO m16.outbox_delivery (event_id, subscriber) SELECT e.id, x.s FROM e CROSS JOIN (VALUES ('workflow'), ('vuln')) x(s);"
clean() { sql "DELETE FROM m16.core_finding WHERE dedup_key LIKE 'n-%'; VACUUM (ANALYZE) m16.core_finding;" >/dev/null; }
loop() { echo "DO \$\$ BEGIN FOR i IN 0..99 LOOP $1 COMMIT; END LOOP; END \$\$;"; }
# the two ways take turns three times: one run differs from the next by more than the lookup costs
for turn in 1 2 3; do
  sql "CHECKPOINT;" >/dev/null
  timed "turn $turn: without a severity (as FEAT-0005 has it)" "$(loop "$(ins "NULL" "")")"
  if [ "$turn" = 1 ]; then timed "        then given their severity by a second write, an event for each" "$(loop "$SECOND")"; fi
  clean; sql "CHECKPOINT;" >/dev/null
  timed "turn $turn: with the severity looked up while registering (the row of the subject, else of the kind)" "$(loop "$(ins "coalesce($(GIVEN t n), $(GIVEN d n))" "$LOOKUP")")"
  if [ "$turn" = 1 ]; then echo "        of 100,000, registered with a severity: $(one "SELECT count(*) FROM m16.core_finding WHERE dedup_key LIKE 'n-%' AND severity IS NOT NULL")"; fi
  clean
done
fi

if part 5; then
echo "== 5. once a day: every open finding compared with the rows, by its identifier, 10,000 findings a transaction"
WALK="DO \$\$ DECLARE last uuid := '00000000-0000-0000-0000-000000000000'; nxt uuid; BEGIN LOOP
    nxt := NULL;
    SELECT p.id INTO nxt FROM (SELECT id FROM m16.core_finding WHERE id > last ORDER BY id LIMIT 10000) p ORDER BY p.id DESC LIMIT 1;
    EXIT WHEN nxt IS NULL;
    $(apply "c.id > last AND c.id <= nxt")
    COMMIT; last := nxt; END LOOP; END \$\$;"
timed "the walk, nothing to write" "$WALK"
sql "UPDATE m16.subject_severity SET $MOVE WHERE subject_id IN (SELECT id FROM m16.weakness WHERE n BETWEEN 9000 AND 9099);" >/dev/null
before=$(one "SELECT count(*) FROM m16.outbox")
timed "the walk after the rows of 100 weaknesses changed behind its back" "$WALK"
echo "   findings it put right: $(( $(one "SELECT count(*) FROM m16.outbox") - before ))"
fi
