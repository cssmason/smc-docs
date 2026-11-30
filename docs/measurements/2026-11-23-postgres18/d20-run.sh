#!/usr/bin/env bash
# D20 (FEAT-0032): changing the formula of the scores, on the data of D16 to D19 (run d19-run.sh first).
# A change to the formula is tried before somebody approves it: what would every weakness score, how many findings
# would show another severity, how many assets another level, what the task module and the exception module say would
# follow. Three changes are tried: A moves one threshold (critical from 85 to 80), B moves the weights (the rating 5
# points a unit instead of 6, known exploitation 50 instead of 40, the probability 30 instead of 25, a public exploit
# 15 instead of 10), C only loosens the factors of assets (criticality 1, 0.95, 0.9, 0.8, unrated 0.9, inside 0.95;
# the second option of SCORE-Q18). Then A is approved: every score is worked out again, the findings are brought in
# line with an event each, the exception module looks at its mute rules again, every asset is worked out, the task
# module follows; and the formula is put back the same way, which leaves the data as it was.
# The other modules cannot read the tables of scoring, so what they are asked is handed over as two arrays (the
# weaknesses and the level each would get), never as a join to the table of the trial.
# One client. PARTS="1" runs only that part; SKIP_SETUP=1 keeps the tables of the last run. Part 2 writes; each of its
# lines ran once.
set -euo pipefail
cd "$(dirname "$0")"; . ./lib.sh; mkdir -p gen
part() { case " ${PARTS:-0 1 2} " in *" $1 "*) return 0 ;; *) return 1 ;; esac; }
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
shown() { # shown <label> <sql whose last line is one value>: how long it took, and the value
  local t0 t1 v; t0=$(date +%s.%N); v=$(sql "$2" | tail -1); t1=$(date +%s.%N)
  printf '%-72s %7.0f ms   %s\n' "$1" "$(echo "($t1 - $t0) * 1000" | bc -l)" "$v"
}
now() { one "SELECT clock_timestamp()"; }
# The statements of D19 (what a finding counts as, the score of an asset, mute rules, dispositions), read from its
# script so that the two cannot drift apart.
D19=$(sed -n '/^RANK()/,/^events()/p' d19-run.sh)
eval "$D19"
STORE true | grep -q 'score >= 85 .*score >= 65 .*score >= 40' && STORE true | grep -q 'ARRAY\[1, 0.9, 0.75, 0.6, 0.75\]' \
  && STORE true | grep -q 'ELSE 0.85 END' || { echo "the statement of D19 that stores an asset is not the one this script expects" >&2; exit 1; }

SEV="(ARRAY['critical', 'high', 'medium', 'low'])"
# what the row core keeps for a subject gives a finding (D17)
ROW_GIVES="CASE c.reported_severity WHEN 'critical' THEN r.on_critical WHEN 'high' THEN r.on_high WHEN 'medium' THEN r.on_medium ELSE r.on_low END"
# The exception module after the severity of some findings moved: matches that hold no longer are ended (the finding is
# of the highest severity now, or above what the rule allows), the rules are looked at for new matches, the dispositions
# follow with their events.
FOLLOW_MUTE() { # FOLLOW_MUTE <sql giving finding_id, each once>
  echo "UPDATE m16.mute_match mm SET ended_at = now() FROM m16.core_finding c, m16.mute_rule m
        WHERE mm.finding_id IN ($1) AND mm.ended_at IS NULL AND c.id = mm.finding_id AND m.id = mm.mute_rule_id
          AND (c.severity = 'critical' OR $(RANK c.severity) < m.max_severity_rank);
        $(MATCH "$1")
        $(DISPOSE "$1")"
}
# a formula: points a unit of the rating, points of known exploitation, of the probability, of a public exploit; where
# critical, high and medium begin; the factors of criticality (critical, high, medium, low, unrated) and of a zone inside
F1="6 40 25 10 85 65 40 1,0.9,0.75,0.6,0.75 0.85"
FA="6 40 25 10 80 65 40 1,0.9,0.75,0.6,0.75 0.85"
FB="5 50 30 15 85 65 40 1,0.9,0.75,0.6,0.75 0.85"
FC="6 40 25 10 85 65 40 1,0.95,0.9,0.8,0.9 0.95"
LEVEL() { echo "CASE WHEN $1 >= $2 THEN 1 WHEN $1 >= $3 THEN 2 WHEN $1 >= $4 THEN 3 ELSE 4 END"; }
# The statement of D19 with the numbers of a formula. Every row gets the number of the formula it was worked out with,
# so a row is written when that number or the level differs too, not only when the score does.
STORE_F() { # STORE_F <formula> <its number> <condition on the finding c>
  local f; read -r -a f <<< "$1"
  STORE "$3" | sed -e "s/score >= 85/score >= ${f[4]}/; s/score >= 65/score >= ${f[5]}/; s/score >= 40/score >= ${f[6]}/" \
                   -e "s/ARRAY\[1, 0.9, 0.75, 0.6, 0.75\]/ARRAY[${f[7]}]/; s/ELSE 0.85 END/ELSE ${f[8]} END/" \
                   -e "s/criticality_rank, exposure, 1\$/criticality_rank, exposure, $2/" \
                   -e "s/exposure = EXCLUDED.exposure, computed_at = now()/exposure = EXCLUDED.exposure, formula_number = EXCLUDED.formula_number, computed_at = now()/" \
                   -e "s/WHERE (t.zone_id, t.score,/WHERE (t.formula_number, t.level_rank, t.zone_id, t.score,/" \
                   -e "s/IS DISTINCT FROM (EXCLUDED.zone_id, EXCLUDED.score,/IS DISTINCT FROM (EXCLUDED.formula_number, EXCLUDED.level_rank, EXCLUDED.zone_id, EXCLUDED.score,/"
}
STORE_F "$F1" 7 true | grep -q 'exposure, 7$' && STORE_F "$F1" 7 true | grep -q 'formula_number = EXCLUDED.formula_number, computed_at' \
  && STORE_F "$F1" 7 true | grep -q 't.formula_number, t.level_rank, t.zone_id' && STORE_F "$F1" 7 true | grep -q 'EXCLUDED.formula_number, EXCLUDED.level_rank, EXCLUDED.zone_id' \
  || { echo "the statement of D19 that stores an asset is not the one this script expects" >&2; exit 1; }

if [ "${SKIP_SETUP:-0}" != 1 ]; then
  # D17 tried rows that move by giving 585 weaknesses another level than their score, and left them so; the scores of
  # assets were last worked out before some of D19's exceptions. A product that runs keeps all of it in line, and a
  # trial is measured against that: the rows, the findings, their mute rules and dispositions, every asset.
  sql "DROP TABLE IF EXISTS m16.realigned;
       CREATE TABLE m16.realigned (finding_id uuid PRIMARY KEY);
       UPDATE m16.subject_severity r SET on_critical = v.s, on_high = v.s, on_medium = v.s, on_low = v.s, updated_at = now()
         FROM (SELECT weakness_id, $SEV[severity_rank] AS s FROM m16.weakness_score) v
         WHERE r.finding_kind = 'vulnerability' AND r.subject_id = v.weakness_id AND (r.on_critical, r.on_high, r.on_medium, r.on_low) IS DISTINCT FROM (v.s, v.s, v.s, v.s);
       WITH u AS (UPDATE m16.core_finding c SET severity = $SEV[s.severity_rank] FROM m16.weakness_score s
                  WHERE s.weakness_id = c.subject_id AND c.state = 'open' AND c.severity IS DISTINCT FROM $SEV[s.severity_rank] RETURNING c.id)
         INSERT INTO m16.realigned SELECT id FROM u;
       ANALYZE m16.realigned;
       $(FOLLOW_MUTE "SELECT finding_id FROM m16.realigned")
       TRUNCATE m16.outbox, m16.outbox_delivery;
       $(STORE true) $(GONE true)" >/dev/null
  sql "VACUUM (ANALYZE) m16.core_finding; VACUUM (ANALYZE) m16.asset_score; VACUUM (ANALYZE) m16.mute_match;" >/dev/null
  psqlf d20-setup.sql >/dev/null
fi

# every weakness under a formula, next to what is kept for it now. A weakness known to be exploited is high at least.
# No hold on the way down: after a change of formula the severity is the level the new score gives.
TRIAL() { # TRIAL <formula>
  set -- $1
  echo "TRUNCATE m16.trial_weakness;
    INSERT INTO m16.trial_weakness (weakness_id, old_score, new_score, old_rank, new_rank, factors)
    SELECT w.id, s.score, n.score, s.severity_rank, LEAST($(LEVEL n.score "$5" "$6" "$7"), CASE WHEN w.known_exploited THEN 2 ELSE 4 END),
           jsonb_build_object('rating', round(p.rating_part, 1), 'exploitation', round(p.exploitation_part, 1), 'knownExploited', w.known_exploited)
    FROM m16.weakness w JOIN m16.weakness_score s ON s.weakness_id = w.id
    CROSS JOIN LATERAL (SELECT w.cvss_base * $1 AS rating_part,
                               CASE WHEN w.known_exploited THEN $2 ELSE coalesce(w.epss_percentile, 0) * $3 + CASE WHEN w.exploit_available THEN $4 ELSE 0 END END AS exploitation_part) p
    CROSS JOIN LATERAL (SELECT LEAST(100, round(p.rating_part + p.exploitation_part))::smallint AS score) n;
    ANALYZE m16.trial_weakness;"
}
MOVED="t.new_rank <> t.old_rank"
# what another module is handed: the weaknesses and the level each would get, as two arrays
HAND() { # HAND <which rows of the trial>
  echo "SELECT coalesce(array_agg(t.weakness_id), '{}'::uuid[]) AS ids, coalesce(array_agg(t.new_rank), '{}'::smallint[]) AS ranks FROM m16.trial_weakness t WHERE $1 \\gset"
}
HANDED="unnest(:'ids'::uuid[], :'ranks'::smallint[]) AS t(weakness_id, new_rank)"
# core: the open findings that would show another severity, by the one they show now and the one they would show
FINDINGS() { # FINDINGS <which rows of the trial are handed over>
  echo "$(HAND "$1")
    SELECT coalesce(string_agg(o || ' to ' || n || ' ' || c, ', ' ORDER BY o, n), 'none') FROM (
      SELECT $(RANK c.severity) AS o, t.new_rank AS n, count(*) AS c
      FROM m16.core_finding c JOIN $HANDED ON t.weakness_id = c.subject_id
      WHERE c.subject_kind = 'weakness' AND c.state = 'open' AND $(RANK c.severity) <> t.new_rank GROUP BY 1, 2) x;"
}
# scoring: every asset under the formula that is tried (what each finding counts as, as D19), against the level kept now
ASSETS() { # ASSETS <formula>
  set -- $1
  echo "WITH k AS (
      SELECT c.asset_id,
             CASE WHEN c.score_effect = 'residual' THEN LEAST(t.new_score, CASE c.residual_risk WHEN 'high' THEN 70 WHEN 'medium' THEN 45 ELSE 20 END) ELSE t.new_score END AS sc,
             CASE WHEN c.score_effect = 'residual' THEN GREATEST(t.new_rank, CASE c.residual_risk WHEN 'high' THEN 2 WHEN 'medium' THEN 3 ELSE 4 END) ELSE t.new_rank END AS rk
      FROM m16.core_finding c JOIN m16.asset a ON a.id = c.asset_id AND a.zone_id = c.zone_id
      JOIN m16.trial_weakness t ON t.weakness_id = c.subject_id
      WHERE c.state = 'open' AND (c.score_effect IS NULL OR c.score_effect <> 'excluded') OFFSET 0),
    g AS (SELECT asset_id, count(*) FILTER (WHERE rk <= 2) AS high_count, max(sc * 10 + 4 - rk) AS top FROM k GROUP BY asset_id),
    calc AS (
      SELECT a.id, a.criticality_rank, z.exposure,
             LEAST(100, g.top / 10 + LEAST(10, 2 * (g.high_count - CASE WHEN 4 - g.top % 10 <= 2 THEN 1 ELSE 0 END))) AS base
      FROM g JOIN m16.asset a ON a.id = g.asset_id JOIN m16.zone z ON z.id = a.zone_id),
    fin AS (SELECT id, round(base * (ARRAY[$8])[criticality_rank] * CASE exposure WHEN 'internet-facing' THEN 1 ELSE $9 END) AS score FROM calc),
    cmp AS (SELECT f.score, s.score AS was, s.level_rank AS o, $(LEVEL f.score "$5" "$6" "$7") AS n FROM fin f JOIN m16.asset_score s ON s.asset_id = f.id)
    SELECT (SELECT count(*) FROM cmp WHERE score <> was) || ' scores would move; levels: '
        || coalesce((SELECT string_agg(o || ' to ' || n || ' ' || c, ', ' ORDER BY o, n) FROM (SELECT o, n, count(*) AS c FROM cmp WHERE o <> n GROUP BY 1, 2) y), 'none');"
}
# workflow: the findings that would get another due date, the tasks that hold them, and the findings in no task that
# would reach the level at which tasks open by themselves (high)
TASKS() { # TASKS <which rows of the trial are handed over>
  echo "$(HAND "$1")
    WITH moved AS MATERIALIZED (
      SELECT tf.finding_id, tf.task_id, tf.zone_id, tf.subject_id, tf.is_covered, t.new_rank, tf.due_at AS old_due,
             tf.counted_from_at + make_interval(days => p.days) AS new_due
      FROM m16.tracked_finding tf JOIN $HANDED ON t.weakness_id = tf.subject_id
      JOIN m16.due_policy p ON p.severity_rank = t.new_rank
      WHERE tf.severity <> p.severity),
    per_task AS (
      SELECT tf.task_id, min(coalesce(m.new_due, tf.due_at)) AS new_due
      FROM m16.tracked_finding tf LEFT JOIN moved m ON m.finding_id = tf.finding_id
      WHERE tf.task_id IN (SELECT task_id FROM moved WHERE task_id IS NOT NULL) GROUP BY tf.task_id),
    placed AS (
      SELECT count(*) AS findings,
             count(DISTINCT (m.zone_id, m.subject_id)) FILTER (WHERE NOT EXISTS (SELECT 1 FROM m16.task k WHERE k.zone_id = m.zone_id AND k.subject_id = m.subject_id)) AS tasks
      FROM moved m WHERE m.task_id IS NULL AND NOT m.is_covered AND m.new_rank <= 2)
    SELECT (SELECT count(*) || ' findings would get another due date (' || count(*) FILTER (WHERE new_due < old_due) || ' sooner, '
                   || count(*) FILTER (WHERE new_due > old_due) || ' later), ' || count(task_id) || ' of them in a task; ' FROM moved)
        || (SELECT count(*) || ' tasks hold such a finding, ' || count(*) FILTER (WHERE pt.new_due <> k.due_at) || ' would get another due date, '
                   || count(*) FILTER (WHERE pt.new_due < now() AND k.due_at >= now()) || ' would be overdue at once; '
            FROM per_task pt JOIN m16.task k ON k.id = pt.task_id)
        || (SELECT findings || ' findings in no task would reach the level at which tasks open, in ' || tasks || ' new tasks' FROM placed);"
}
# exception: the muted findings that would match no mute rule any more, and the findings that would match one
MUTES() { # MUTES <which rows of the trial are handed over>
  echo "$(HAND "$1")
    WITH f AS MATERIALIZED (
      SELECT c.id, c.zone_id, c.subject_id, c.disposition, t.new_rank
      FROM m16.core_finding c JOIN $HANDED ON t.weakness_id = c.subject_id
      WHERE c.subject_kind = 'weakness' AND c.state = 'open' AND $(RANK c.severity) <> t.new_rank AND c.disposition <> 'excepted'),
    would AS (
      SELECT DISTINCT f.id FROM f JOIN m16.zone_under u ON u.zone_id = f.zone_id JOIN m16.mute_rule m ON m.zone_id = u.under_id AND m.state = 'active'
      WHERE f.new_rank <> 1 AND f.new_rank >= m.max_severity_rank AND (m.subject_id IS NULL OR m.subject_id = f.subject_id)
        AND NOT EXISTS (SELECT 1 FROM m16.weakness w WHERE w.id = f.subject_id AND w.known_exploited))
    SELECT count(*) FILTER (WHERE f.disposition = 'muted' AND w.id IS NULL) || ' muted findings would be muted no longer, '
        || count(*) FILTER (WHERE f.disposition = 'none' AND w.id IS NOT NULL) || ' findings would become muted'
    FROM f LEFT JOIN would w ON w.id = f.id;"
}
try() { # try <name> <formula> [anything: also with every row handed over]
  echo "-- $1"
  timed "  scoring: every weakness under the formula" "$(TRIAL "$2")"
  echo "     weaknesses whose score moves: $(one "SELECT count(*) FROM m16.trial_weakness WHERE new_score <> old_score"); whose level moves: $(one "SELECT count(*) FROM m16.trial_weakness t WHERE $MOVED") ($(one "SELECT coalesce(string_agg(o || ' to ' || n || ' ' || c, ', ' ORDER BY o, n), 'none') FROM (SELECT old_rank o, new_rank n, count(*) c FROM m16.trial_weakness t WHERE $MOVED GROUP BY 1, 2) x"))"
  shown "  core: open findings that would show another severity" "$(FINDINGS "$MOVED")"
  shown "  scoring: assets" "$(ASSETS "$2")"
  shown "  workflow" "$(TASKS "$MOVED")"
  shown "  exception" "$(MUTES "$MOVED")"
  if [ -n "${3:-}" ]; then
    echo "   the same answers when every weakness is handed over, not only those whose level moves (as on the day scoring is switched on):"
    shown "  core" "$(FINDINGS true)"
    shown "  workflow" "$(TASKS true)"
    shown "  exception" "$(MUTES true)"
  fi
}
state() { # the numbers that have to come back when the formula is put back
  echo "$1: findings by severity $(one "SELECT string_agg(c::text, '/' ORDER BY r) FROM (SELECT $(RANK severity) r, count(*) c FROM m16.core_finding WHERE state = 'open' GROUP BY 1) t"), muted $(one "SELECT count(*) FROM m16.core_finding WHERE state = 'open' AND disposition = 'muted'"), open matches $(one "SELECT count(*) FROM m16.mute_match WHERE ended_at IS NULL"); weakness scores $(one "SELECT left(md5(string_agg(weakness_id::text || score || severity_rank || factors::text, ',' ORDER BY weakness_id)), 8) FROM m16.weakness_score"); assets by level $(levels), sum of scores $(one "SELECT sum(score) FROM m16.asset_score"); tasks $(one "SELECT count(*) FROM m16.task"), overdue $(one "SELECT count(*) FROM m16.task WHERE due_at < now()"), findings in a task $(one "SELECT count(task_id) FROM m16.tracked_finding")"
}

if part 0; then
echo "== 0. the data"
echo "weaknesses by level (1 critical to 4 low): $(one "SELECT string_agg(severity_rank || ': ' || c, ', ' ORDER BY severity_rank) FROM (SELECT severity_rank, count(*) c FROM m16.weakness_score GROUP BY 1) t")"
echo "open findings: $(one "SELECT count(*) FROM m16.core_finding WHERE state = 'open'"); not in line with the level of their weakness: $(one "SELECT count(*) FROM m16.core_finding c JOIN m16.weakness_score s ON s.weakness_id = c.subject_id WHERE c.state = 'open' AND c.severity <> $SEV[s.severity_rank]")"
[ "${SKIP_SETUP:-0}" = 1 ] || echo "brought in line before the run (left as it was by D17): $(one "SELECT count(*) FROM m16.realigned") findings"
echo "mute rules in effect by the most severe level they take (2 high, 3 medium, 4 low): $(one "SELECT string_agg(max_severity_rank || ': ' || c, ', ' ORDER BY max_severity_rank) FROM (SELECT max_severity_rank, count(*) c FROM m16.mute_rule WHERE state = 'active' GROUP BY 1) t")"
echo "rows the task module keeps: $(one "SELECT count(*) FROM m16.tracked_finding"), $(one "SELECT pg_size_pretty(pg_total_relation_size('m16.tracked_finding'))") with indexes"
state "now"
fi

if part 1; then
echo "== 1. three changes tried (levels: 1 critical, 2 high, 3 medium, 4 low)"
try "the formula in force, tried against itself: nothing may move" "$F1"
try "A: critical begins at 80 instead of 85" "$FA" all
try "B: other weights (rating 5 a unit, known exploitation 50, probability 30, public exploit 15)" "$FB"
try "C: looser factors for assets (criticality 1, 0.95, 0.9, 0.8, unrated 0.9; inside 0.95)" "$FC"
fi

if part 2; then
echo "== 2. A is approved, and afterwards the formula is put back"
approve() { # approve <formula> <its number>: what follows an approval, each step timed
  sql "$(TRIAL "$1")
       DROP TABLE IF EXISTS m16.moved_subject, m16.moved_finding;
       CREATE TABLE m16.moved_subject (subject_id uuid PRIMARY KEY);
       CREATE TABLE m16.moved_finding (n bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY, finding_id uuid NOT NULL);" >/dev/null
  local t0; t0=$(now)
  timed "  scoring: the score of every weakness kept with the number of the new formula" "UPDATE m16.weakness_score s SET score = t.new_score, severity_rank = t.new_rank, factors = t.factors, formula_number = $2, computed_at = CASE WHEN (s.score, s.severity_rank) IS DISTINCT FROM (t.new_score, t.new_rank) THEN now() ELSE s.computed_at END, updated_at = now(), version = s.version + 1 FROM m16.trial_weakness t WHERE t.weakness_id = s.weakness_id;"
  timed "  core: the row of each subject (only rows that changed)" "WITH u AS (UPDATE m16.subject_severity r SET on_critical = $SEV[t.new_rank], on_high = $SEV[t.new_rank], on_medium = $SEV[t.new_rank], on_low = $SEV[t.new_rank], updated_at = now() FROM m16.trial_weakness t WHERE r.finding_kind = 'vulnerability' AND r.subject_id = t.weakness_id AND r.on_critical IS DISTINCT FROM $SEV[t.new_rank] RETURNING r.subject_id) INSERT INTO m16.moved_subject SELECT subject_id FROM u;"
  echo "     weaknesses whose score or level changed: $(one "SELECT count(*) FROM m16.weakness_score WHERE computed_at > '$t0'"); rows of subjects changed: $(one "SELECT count(*) FROM m16.moved_subject")"
  timed "  core: the findings of those subjects brought in line, 10,000 a transaction, an event each for four subscribers" "DO \$\$ DECLARE written int; ids uuid[]; BEGIN
      SELECT array_agg(subject_id) INTO ids FROM m16.moved_subject;
      LOOP
        WITH todo AS (
          SELECT c.id, $ROW_GIVES AS severity FROM m16.core_finding c JOIN m16.subject_severity r ON r.finding_kind = c.kind AND r.subject_id = c.subject_id
          WHERE c.subject_kind = 'weakness' AND c.subject_id = ANY (ids) AND c.state = 'open' AND c.severity IS DISTINCT FROM $ROW_GIVES LIMIT 10000),
        u AS (UPDATE m16.core_finding c SET severity = todo.severity, updated_at = now(), version = c.version + 1 FROM todo WHERE c.id = todo.id
              RETURNING c.id, c.zone_id, c.version, new.severity AS severity, old.severity AS shown_before),
        e AS (INSERT INTO m16.outbox (name, entity_kind, entity_id, entity_version, payload)
              SELECT 'smc.core.finding-severity-changed', 'finding', id, version,
                     jsonb_build_object('kind', 'vulnerability', 'zoneId', zone_id, 'severity', severity, 'previousSeverity', shown_before)
              FROM u RETURNING id, entity_id),
        k AS (INSERT INTO m16.moved_finding (finding_id) SELECT entity_id FROM e RETURNING 1),
        d AS (INSERT INTO m16.outbox_delivery (event_id, subscriber) SELECT e.id, x.s FROM e CROSS JOIN (VALUES ('workflow'), ('vuln'), ('scoring'), ('exception')) x(s) RETURNING 1)
        SELECT count(*) INTO written FROM k;
        EXIT WHEN written = 0; COMMIT;
      END LOOP; END \$\$;"
  echo "     findings written: $(one "SELECT count(*) FROM m16.moved_finding"); deliveries: $(one "SELECT count(*) FROM m16.outbox_delivery")"
  sql "ANALYZE m16.moved_finding; TRUNCATE m16.outbox, m16.outbox_delivery;" >/dev/null
  t0=$(now)
  timed "  exception: the mute rules looked at again for those findings, their dispositions, 5,000 a transaction" "DO \$\$ DECLARE lo bigint := 0; hi bigint; BEGIN
      SELECT coalesce(max(n), 0) INTO hi FROM m16.moved_finding;
      WHILE lo < hi LOOP
        $(FOLLOW_MUTE "SELECT finding_id FROM m16.moved_finding WHERE n > lo AND n <= lo + 5000")
        COMMIT; lo := lo + 5000;
      END LOOP; END \$\$;"
  echo "     matches ended: $(one "SELECT count(*) FROM m16.mute_match WHERE ended_at > '$t0'"); new matches: $(one "SELECT count(*) FROM m16.mute_match WHERE matched_at > '$t0'"); findings whose disposition changed: $(one "SELECT count(*) FROM m16.outbox")"
  t0=$(now)
  timed "  scoring: every asset worked out, 20,000 a transaction" "DO \$\$ DECLARE lo int := 0; BEGIN WHILE lo < 300000 LOOP $(STORE_F "$1" "$2" "c.asset_id IN (SELECT id FROM m16.asset WHERE n >= lo AND n < lo + 20000)") COMMIT; lo := lo + 20000; END LOOP; END \$\$;"
  echo "     asset rows written: $(rewritten "$t0"); still on another formula: $(one "SELECT count(*) FROM m16.asset_score WHERE formula_number <> $2")"
  timed "  workflow: the due date of each of those findings and of its task; findings with no task find or open one" "BEGIN;
      CREATE TEMP TABLE touched (task_id uuid) ON COMMIT DROP;
      WITH u AS (UPDATE m16.tracked_finding tf SET severity = c.severity, due_at = tf.counted_from_at + make_interval(days => p.days), is_covered = c.disposition <> 'none'
                 FROM m16.moved_finding o JOIN m16.core_finding c ON c.id = o.finding_id JOIN m16.due_policy p ON p.severity = c.severity
                 WHERE tf.finding_id = o.finding_id RETURNING tf.task_id)
        INSERT INTO touched SELECT DISTINCT task_id FROM u WHERE task_id IS NOT NULL;
      INSERT INTO m16.task (id, zone_id, subject_id, due_at, open_count)
        SELECT uuidv7(), tf.zone_id, tf.subject_id, min(tf.due_at), 0
        FROM m16.tracked_finding tf JOIN m16.moved_finding o ON o.finding_id = tf.finding_id
        WHERE tf.task_id IS NULL AND NOT tf.is_covered AND tf.severity IN ('critical', 'high') GROUP BY tf.zone_id, tf.subject_id
        ON CONFLICT (zone_id, subject_id) DO NOTHING;
      WITH j AS (UPDATE m16.tracked_finding tf SET task_id = k.id FROM m16.moved_finding o, m16.task k
                 WHERE o.finding_id = tf.finding_id AND tf.task_id IS NULL AND NOT tf.is_covered AND tf.severity IN ('critical', 'high')
                   AND k.zone_id = tf.zone_id AND k.subject_id = tf.subject_id RETURNING k.id)
        INSERT INTO touched SELECT DISTINCT id FROM j;
      UPDATE m16.task k SET due_at = x.due_at, open_count = x.c
        FROM (SELECT tf.task_id, min(tf.due_at) FILTER (WHERE NOT tf.is_covered) AS due_at, count(*) FILTER (WHERE NOT tf.is_covered)::int AS c
              FROM m16.tracked_finding tf WHERE tf.task_id IN (SELECT task_id FROM touched) GROUP BY 1) x
        WHERE k.id = x.task_id AND (k.due_at, k.open_count) IS DISTINCT FROM (x.due_at, x.c);
      COMMIT;"
  sql "TRUNCATE m16.outbox, m16.outbox_delivery;" >/dev/null
}
state "before"
echo "-- A approved"
approve "$FA" 2
state "after A"
echo "-- the formula put back"
approve "$F1" 3
# a finding that is muted again leaves its task, and a task opened for such findings goes with them
sql "UPDATE m16.tracked_finding SET task_id = NULL WHERE is_covered AND task_id IS NOT NULL;
     DELETE FROM m16.task k WHERE NOT EXISTS (SELECT 1 FROM m16.tracked_finding tf WHERE tf.task_id = k.id);
     DROP TABLE IF EXISTS m16.moved_subject, m16.moved_finding;
     UPDATE m16.weakness_score SET formula_number = 1; UPDATE m16.asset_score SET formula_number = 1; VACUUM (ANALYZE) m16.weakness_score;
     VACUUM (ANALYZE) m16.core_finding; VACUUM (ANALYZE) m16.asset_score; VACUUM (ANALYZE) m16.tracked_finding; VACUUM (ANALYZE) m16.mute_match; ANALYZE m16.task;" >/dev/null
state "put back"
echo "open findings not in line with the level of their weakness afterwards: $(one "SELECT count(*) FROM m16.core_finding c JOIN m16.weakness_score s ON s.weakness_id = c.subject_id WHERE c.state = 'open' AND c.severity <> $SEV[s.severity_rank]")"
fi
