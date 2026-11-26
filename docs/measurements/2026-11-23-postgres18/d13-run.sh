#!/usr/bin/env bash
# D13 (FEAT-0016): tasks from findings. The task module keeps a row for every open finding and groups findings into
# tasks. What the lists of findings cost for a caller with one zone, twenty, a hundred and every zone; what it costs
# to follow the findings as they come and go (one finding a transaction, as an event of the outbox would be handled);
# what a person opening tasks from 200 picked findings costs; and whether two writers can open two tasks for one key.
# One client, 3 s per cell, unless a line says otherwise.
set -euo pipefail
cd "$(dirname "$0")"; . ./lib.sh; mkdir -p gen
if [ "${SKIP_SETUP:-0}" != 1 ]; then psqlf d11-setup.sql >/dev/null 2>&1; psqlf d12-setup.sql >/dev/null 2>&1; fi
psqlf d13-setup.sql >/dev/null 2>&1
run() {
  printf 'SET client_min_messages = warning;\n%s\n' "$1" > "$STAGE/run.sql"; chmod a+r "$STAGE/run.sql"
  local out; out=$({ psqlm "-At -f $STAGE/run.sql" 2>&1 || true; } | grep -v -e '^BEGIN$' -e '^SET$' -e '^ROLLBACK$' -e '^COMMIT$' -e '^$')
  if grep -q 'ERROR:' <<<"$out"; then grep -m1 'ERROR:' <<<"$out" | sed -e 's/^.*ERROR: */refused: /'; else tail -1 <<<"$out"; fi
}
one() { psqlm "-At -c \"$1\""; }
cell() { bench "gen/$1.sql" 1 "${SECS:-3}" | sed 's/ tps, / tps /'; }
# pgbench with several clients; prints tps, latency and how many transactions failed
many() { # many <file> <clients> <seconds>
  cp "gen/$1.sql" "$STAGE/"; chmod a+r "$STAGE/$1.sql"
  as_pg "$PGBIN/pgbench -n -p $PGPORT -U $PGSUPER -f $STAGE/$1.sql -c $2 -j $2 -T $3 $MDB" 2>&1 \
    | awk '/latency average/{lat=$4} /^tps = /{tps=$3} /number of failed transactions/{f=$5} /number of transactions actually processed/{n=$6} END{printf "%d done, %.0f tps, %.3f ms, %s failed\n", n, tps, lat, f}'
}
owner() { printf 'SET client_min_messages = warning;\nSET ROLE m9_owner;\n%s\n' "$1" > "$STAGE/owner.sql"; chmod a+r "$STAGE/owner.sql"; psqlm "-At -f $STAGE/owner.sql" | grep -v -e '^SET$' -e '^$' || true; }
timed() { # timed <sql>: the time psql reports for the longest statement, in ms
  printf 'SET client_min_messages = warning;\n\\timing on\n%s\n' "$1" > "$STAGE/timed.sql"; chmod a+r "$STAGE/timed.sql"
  psqlm "-At -f $STAGE/timed.sql" 2>&1 | awk '/^Time:/{if ($2 + 0 > t) t = $2 + 0} END{printf "%.0f ms\n", t}'
}
AS="BEGIN; SET LOCAL ROLE m9_module; SELECT set_config('app.zones', zones, true) IS NOT NULL FROM m9.caller WHERE name ="
JOB="BEGIN;\nSET LOCAL ROLE m9_module;\nSELECT set_config('app.zones', zones, true) FROM m9.caller WHERE name = 'all';\n"
mk() { printf "BEGIN;\nSET LOCAL ROLE m9_module;\nSELECT set_config('app.zones', zones, true) FROM m9.caller WHERE name = '%s';\n%s\nCOMMIT;\n" "$2" "$3" > "gen/$1.sql"; }
mkoff() { printf "BEGIN;\nSET LOCAL ROLE m9_module;\nSET LOCAL enable_bitmapscan = off;\nSELECT set_config('app.zones', zones, true) FROM m9.caller WHERE name = '%s';\n%s\nCOMMIT;\n" "$2" "$3" > "gen/$1.sql"; }
Z40=$(one "SELECT id FROM m9.zone WHERE n = 40"); C3=$(one "SELECT id FROM m9.control WHERE n = 3")

echo "== 0. what there is"
echo "findings core holds: $(one "SELECT count(*) || ' open, ' || count(*) FILTER (WHERE opened_at > first_seen_at) || ' of them came back after being resolved' FROM m9.finding")"
echo "assignment rules: $(one "SELECT count(*) FROM m9.assignment_rule"); lines of the due policy: $(one "SELECT count(*) FROM m9.due_policy"); zones: $(one "SELECT count(*) FROM m9.zone")"

echo "== 1. the first load: every open finding gets its row, with its due date"
LOAD="WITH days AS MATERIALIZED (
  SELECT z.id AS zone_id, r.rank, d.days, d.grace_days, d.policy_id
  FROM m9.zone z CROSS JOIN (VALUES (1::smallint), (2::smallint), (3::smallint), (4::smallint)) r(rank)
  CROSS JOIN LATERAL m9.due_for(r.rank, z.id, now()) d)
INSERT INTO m9.tracked_finding (finding_id, finding_kind, zone_id, asset_id, subject_kind, subject_id, title, severity_rank,
  severity_source, first_seen_at, counted_from_at, due_at, due_days, grace_days, due_policy_id, finding_version)
SELECT f.id, f.kind, f.zone_id, f.asset_id, f.subject_kind, f.subject_id, f.title, s.rank,
  CASE WHEN f.severity IS NOT NULL THEN 'scored' WHEN f.reported_severity IS NOT NULL THEN 'reported' ELSE 'none' END,
  f.first_seen_at, f.opened_at, f.opened_at + d.days * interval '24 hours', d.days, d.grace_days, d.policy_id, f.version
FROM m9.pub_finding f
CROSS JOIN LATERAL (SELECT (CASE coalesce(f.severity, f.reported_severity) WHEN 'critical' THEN 1 WHEN 'high' THEN 2 WHEN 'medium' THEN 3 ELSE 4 END)::smallint AS rank) s
JOIN days d ON d.zone_id = f.zone_id AND d.rank = s.rank
WHERE f.state = 'open' AND NOT EXISTS (SELECT 1 FROM m9.tracked_finding t WHERE t.finding_id = f.id)"
echo "in one statement, the job with every zone named: $(timed "BEGIN; SET LOCAL ROLE m9_module; SELECT set_config('app.zones', zones, true) IS NOT NULL FROM m9.caller WHERE name = 'all'; $LOAD; COMMIT;")"
vac() { as_pg "$PGBIN/psql -X -q -p $PGPORT -U $PGSUPER -d $MDB $(printf -- "-c 'VACUUM (ANALYZE) m9.%s' " "$@")"; }
vac tracked_finding
echo "rows: $(one "SELECT count(*) || ', ' || count(*) FILTER (WHERE due_at < now()) || ' past their due date on the first day; ' || pg_size_pretty(pg_table_size('m9.tracked_finding')) || ' table, ' || pg_size_pretty(pg_indexes_size('m9.tracked_finding')) || ' indexes' FROM m9.tracked_finding")"
echo "by days allowed: $(one "SELECT string_agg(due_days || ' days ' || n, ', ' ORDER BY due_days) FROM (SELECT due_days, count(*) n FROM m9.tracked_finding GROUP BY 1) t")"
one "SELECT '  ' || indexrelname || ' ' || pg_size_pretty(pg_relation_size(indexrelid)) FROM pg_stat_user_indexes WHERE schemaname = 'm9' AND relname = 'tracked_finding' ORDER BY 1"

echo "== 2. who reads the rows"
for c in one twenty hundred all nobody; do
  echo "$c: $(run "$AS '$c'; SELECT count(*) || ' findings' FROM m9.tracked_finding; ROLLBACK;")"
done
echo "no scope set at all: $(run "BEGIN; SET LOCAL ROLE m9_module; SELECT count(*) || ' findings' FROM m9.tracked_finding; ROLLBACK;")"
echo "one zone writes a row into the zone next to it: $(run "$AS 'one'; UPDATE m9.tracked_finding SET zone_id = (SELECT id FROM m9.zone WHERE n = 41) WHERE finding_id = (SELECT finding_id FROM m9.tracked_finding LIMIT 1); ROLLBACK;")"

lists() { # lists <prefix> <table>: the lists of findings, for the four callers
  local p=$1 tb=$2
  local COLS="t.finding_id, t.finding_kind, t.zone_id, t.asset_id, t.subject_id, t.title, t.severity_rank, t.severity_source, t.first_seen_at, t.counted_from_at, t.due_at, t.task_id"
  local ZONES="unnest(string_to_array(current_setting('app.zones', true), ',')::uuid[]) z(id)"
  # a page, then the name of the device and the number of the task for the rows of the page
  page() { echo "SELECT p.*, (SELECT a.name FROM m9.pub_asset a WHERE a.id = p.asset_id), (SELECT k.number FROM m9.task k WHERE k.id = p.task_id) FROM ($1) p ORDER BY ${2//t./p.};"; }
  whole() { page "SELECT $COLS FROM m9.$tb t WHERE $1 ORDER BY $2 LIMIT 51" "$2"; }
  perzone() { page "SELECT t.* FROM $ZONES CROSS JOIN LATERAL (SELECT $COLS FROM m9.$tb t WHERE t.zone_id = z.id AND $1 ORDER BY $2 LIMIT 51) t ORDER BY $2 LIMIT 51" "$2"; }
  local IDS; IDS=$(one "SELECT string_agg(quote_literal(finding_id), ',') FROM (SELECT finding_id FROM m9.$tb WHERE zone_id = '$Z40' ORDER BY finding_id LIMIT 50) t")
  for c in one twenty hundred all; do
    mk "$p-due-$c"      "$c" "$(whole "t.task_id IS NULL" "t.due_at, t.finding_id")"
    mkoff "$p-odue-$c"  "$c" "$(whole "t.task_id IS NULL" "t.due_at, t.finding_id")"
    mk "$p-zdue-$c"     "$c" "$(perzone "t.task_id IS NULL" "t.due_at, t.finding_id")"
    mkoff "$p-ozdue-$c" "$c" "$(perzone "t.task_id IS NULL" "t.due_at, t.finding_id")"
    mkoff "$p-osev-$c"  "$c" "$(whole "t.task_id IS NULL" "t.severity_rank, t.due_at, t.finding_id")"
    mk "$p-zsev-$c"     "$c" "$(perzone "t.task_id IS NULL" "t.severity_rank, t.due_at, t.finding_id")"
    mkoff "$p-ocrit-$c" "$c" "$(whole "t.task_id IS NULL AND t.severity_rank = 1" "t.due_at, t.finding_id")"
    mk "$p-zcrit-$c"    "$c" "$(perzone "t.task_id IS NULL AND t.severity_rank = 1" "t.due_at, t.finding_id")"
    mkoff "$p-oevery-$c" "$c" "$(whole "true" "t.due_at, t.finding_id")"
    mk "$p-zevery-$c"   "$c" "$(perzone "true" "t.due_at, t.finding_id")"
    mkoff "$p-osubject-$c" "$c" "$(whole "t.subject_id = '$C3'" "t.due_at, t.finding_id")"
    mk "$p-zsubject-$c" "$c" "$(perzone "t.subject_id = '$C3'" "t.due_at, t.finding_id")"
    mkoff "$p-ids-$c"   "$c" "$(page "SELECT $COLS FROM m9.$tb t WHERE t.finding_id = ANY (ARRAY[$IDS]::uuid[])" "t.finding_id")"
    mk "$p-count-$c"    "$c" "SELECT count(*) FROM (SELECT 1 FROM m9.$tb t WHERE t.task_id IS NULL LIMIT 10001) c;"
    mk "$p-zcount-$c"   "$c" "SELECT count(*) FROM (SELECT 1 FROM $ZONES CROSS JOIN LATERAL (SELECT 1 FROM m9.$tb t WHERE t.zone_id = z.id AND t.task_id IS NULL LIMIT 10001) t LIMIT 10001) c;"
    mk "$p-bysev-$c"    "$c" "SELECT t.severity_rank, count(*) FROM m9.$tb t WHERE t.task_id IS NULL GROUP BY 1;"
    mk "$p-byzone-$c"   "$c" "SELECT t.zone_id, count(*) FROM m9.$tb t WHERE t.task_id IS NULL GROUP BY 1;"
  done
  printf '%-66s' ""; for c in one twenty hundred all; do printf '%-22s' "$c"; done; echo
  for q in due odue zdue ozdue osev zsev ocrit zcrit oevery zevery osubject zsubject ids count zcount bysev byzone; do
    case $q in
      due) n="without a task, due first: in order, whole table";; odue) n="without a task, due first: in order, bitmap scans off";; zdue) n="without a task, due first: top of each zone, merged";; ozdue) n="without a task, due first: top of each zone, bitmaps off";;
      osev) n="without a task, most severe first: in order, bitmaps off";; zsev) n="without a task, most severe first: top of each zone";;
      ocrit) n="without a task, critical only: in order, bitmaps off";; zcrit) n="without a task, critical only: top of each zone";;
      oevery) n="every finding, due first: in order, bitmaps off";; zevery) n="every finding, due first: top of each zone";;
      osubject) n="the findings about one control: in order, bitmaps off";; zsubject) n="the findings about one control: top of each zone";;
      ids) n="fifty findings by their ids, bitmap scans off";;
      count) n="how many without a task, counted up to 10,001";; zcount) n="how many without a task, up to 10,001, zone by zone";;
      bysev) n="how many without a task, by severity, counted to the end";; byzone) n="how many without a task, by zone, counted to the end";;
    esac
    printf '%-66s' "$n"; for c in one twenty hundred all; do printf '%-22s' "$(cell "$p-$q-$c")"; done; echo
  done
}
echo "== 3. the lists while nothing has a task yet (first page of 50, one more row read to know there is a next page)"
lists d13a tracked_finding

echo "== 4. a person picks the 200 findings due first in their zone and opens tasks from them"
PICK="ARRAY(SELECT finding_id FROM m9.tracked_finding WHERE task_id IS NULL ORDER BY due_at, finding_id LIMIT 200)"
mk d13-preview one "SELECT count(*), sum(finding_count) FROM m9.preview_batch($PICK);"
printf "BEGIN;\nSET LOCAL ROLE m9_module;\nSELECT set_config('app.zones', zones, true) FROM m9.caller WHERE name = 'one';\nSELECT * FROM m9.open_batch($PICK, 'alice');\nROLLBACK;\n" > gen/d13-open.sql
echo "what it would become: $(run "$AS 'one'; SELECT count(*) || ' tasks for ' || sum(finding_count) || ' findings, ' || count(joins_task) || ' of them joining a task that is there' FROM m9.preview_batch($PICK); ROLLBACK;")"
echo "the preview: $(cell d13-preview)"
echo "opening them (rolled back each time): $(cell d13-open)"
echo "the same batch sent twice: $(run "$AS 'one'; CREATE TEMP TABLE pick AS SELECT unnest($PICK) AS id; SELECT * FROM m9.open_batch(ARRAY(SELECT id FROM pick), 'alice'); SELECT 'second time: ' || opened || ' opened, ' || joined || ' joined' FROM m9.open_batch(ARRAY(SELECT id FROM pick), 'alice'); ROLLBACK;")"
OTHER=$(one "SELECT string_agg(quote_literal(finding_id), ',') FROM (SELECT finding_id FROM m9.tracked_finding WHERE zone_id = (SELECT id FROM m9.zone WHERE n = 41) ORDER BY finding_id LIMIT 200) t")
echo "findings of another zone in the batch are left alone: $(run "$AS 'one'; SELECT opened + joined || ' placed of 200 picked in the zone next to it' FROM m9.open_batch(ARRAY[$OTHER]::uuid[], 'alice'); ROLLBACK;")"

echo "== 5. findings arrive (one a transaction, the job with every zone named)"
# 156,000 more findings, in the order of their zone and control, so that findings of one key come one after the other
owner "
INSERT INTO m9.finding (kind, dedup_key, title, zone_id, asset_id, subject_kind, subject_id, reported_severity, first_seen_at, opened_at, last_seen_at, source_observed_at)
SELECT 'compliance', r.control_id || ':' || r.asset_id, 'Control ' || r.control_code, r.zone_id, r.asset_id, 'control', r.control_id,
  (ARRAY['critical', 'high', 'medium', 'low'])[r.severity_rank], now(), now(), now(), now()
FROM m9.evaluation_result r JOIN m9.device d ON d.id = r.asset_id JOIN m9.control c ON c.id = r.control_id
WHERE r.outcome = 'pass' AND (d.n * 31 + c.n * 17) % 100 BETWEEN 15 AND 27
ON CONFLICT DO NOTHING;
CREATE TABLE m9.arrival AS SELECT row_number() OVER (ORDER BY f.zone_id, f.subject_id, f.id) AS n, f.id AS finding_id
FROM m9.finding f WHERE NOT EXISTS (SELECT 1 FROM m9.tracked_finding t WHERE t.finding_id = f.id);
ALTER TABLE m9.arrival ADD PRIMARY KEY (n);
CREATE SEQUENCE m9.arrival_seq; CREATE SEQUENCE m9.resolve_seq;
GRANT SELECT ON m9.arrival TO m9_module; GRANT USAGE ON SEQUENCE m9.arrival_seq, m9.resolve_seq TO m9_module;
ANALYZE m9.arrival; ANALYZE m9.finding;" >/dev/null
echo "waiting to arrive: $(one "SELECT count(*) FROM m9.arrival")"
printf "$JOB""SELECT m9.sync_finding((SELECT finding_id FROM m9.arrival WHERE n = (SELECT nextval('m9.arrival_seq'))));\nCOMMIT;\n" > gen/d13-arrive.sql
DIFFER="SELECT count(*) || ' tasks differ' FROM m9.task k CROSS JOIN LATERAL (SELECT count(*)::int AS total, (count(*) FILTER (WHERE i.resolved_at IS NULL))::int AS open FROM m9.task_item i WHERE i.task_id = k.id AND i.released_at IS NULL) s WHERE k.finding_count <> s.total OR k.open_finding_count <> s.open"
state() { one "SELECT (SELECT count(*) FROM m9.tracked_finding) || ' rows, ' || (SELECT count(*) FROM m9.tracked_finding WHERE task_id IS NULL) || ' without a task; ' || (SELECT count(*) FROM m9.task) || ' tasks, ' || (SELECT count(*) FROM m9.task WHERE state IN ('open', 'in-progress', 'pending-confirmation')) || ' unfinished'"; }
TEN=""; for _ in 1 2 3 4 5 6 7 8 9 10; do TEN="${TEN}SELECT m9.sync_finding((SELECT finding_id FROM m9.arrival WHERE n = (SELECT nextval('m9.arrival_seq'))));\\n"; done
printf "$JOB$TEN""COMMIT;\n" > gen/d13-arrive10.sql
echo "no kind opens tasks by itself, 1 client:  $(many d13-arrive 1 3)"
echo "the same, ten findings a transaction:     $(many d13-arrive10 1 3)"
echo "no kind opens tasks by itself, 8 clients: $(many d13-arrive 8 3)"
# where the time of one arrival goes: each step timed over 300 findings in one transaction, then rolled back
cat > "$STAGE/steps.sql" <<'SQL'
SET client_min_messages = notice;
BEGIN;
SET LOCAL ROLE m9_module;
SELECT set_config('app.zones', zones, true) IS NOT NULL FROM m9.caller WHERE name = 'all';
DO $$
DECLARE t0 timestamptz; f m9.finding; t m9.tracked_finding; d record; g record; r text; fid uuid; a uuid[]; acc float8[] := ARRAY[0, 0, 0, 0, 0, 0, 0];
BEGIN
  FOR i IN 1..300 LOOP
    SELECT finding_id INTO fid FROM m9.arrival WHERE n = 140000 + i;
    t0 := clock_timestamp(); SELECT * INTO f FROM m9.pub_finding WHERE id = fid; acc[1] := acc[1] + extract(epoch FROM clock_timestamp() - t0);
    t0 := clock_timestamp(); SELECT * INTO t FROM m9.tracked_finding WHERE finding_id = fid FOR UPDATE; acc[2] := acc[2] + extract(epoch FROM clock_timestamp() - t0);
    t0 := clock_timestamp(); SELECT * INTO d FROM m9.due_for(2::smallint, f.zone_id, f.opened_at); acc[3] := acc[3] + extract(epoch FROM clock_timestamp() - t0);
    t0 := clock_timestamp();
    INSERT INTO m9.tracked_finding (finding_id, finding_kind, zone_id, asset_id, subject_kind, subject_id, title, severity_rank,
      severity_source, first_seen_at, counted_from_at, due_at, due_days, grace_days, due_policy_id, finding_version)
    VALUES (f.id, f.kind, f.zone_id, f.asset_id, f.subject_kind, f.subject_id, f.title, 2, 'reported', f.first_seen_at, f.opened_at,
      d.due_at, d.days, d.grace_days, d.policy_id, f.version);
    acc[4] := acc[4] + extract(epoch FROM clock_timestamp() - t0);
    t0 := clock_timestamp(); SELECT * INTO g FROM m9.group_for(f.zone_id, f.asset_id); acc[5] := acc[5] + extract(epoch FROM clock_timestamp() - t0);
    t0 := clock_timestamp(); r := m9.place_finding(fid, g.group_id, g.rule_id, 'x', false); acc[6] := acc[6] + extract(epoch FROM clock_timestamp() - t0);
    t0 := clock_timestamp(); a := string_to_array(current_setting('app.zones', true), ',')::uuid[]; acc[7] := acc[7] + extract(epoch FROM clock_timestamp() - t0);
  END LOOP;
  RAISE NOTICE 'ms: read the finding %, look for its row %, work out the days %, write the row %, find the group %, look for a task %; turning the scope of 400 zones into an array, once: %',
    round((acc[1] * 1000 / 300)::numeric, 3), round((acc[2] * 1000 / 300)::numeric, 3), round((acc[3] * 1000 / 300)::numeric, 3), round((acc[4] * 1000 / 300)::numeric, 3),
    round((acc[5] * 1000 / 300)::numeric, 3), round((acc[6] * 1000 / 300)::numeric, 3), round((acc[7] * 1000 / 300)::numeric, 3);
END $$;
ROLLBACK;
SQL
chmod a+r "$STAGE/steps.sql"
echo "  the steps of one arrival, $(psqlm "-f $STAGE/steps.sql" 2>&1 | sed -n 's/^.*NOTICE: *//p')"
echo "  after: $(state)"
owner "UPDATE m9.grouping_rule SET is_auto_open_enabled = true, auto_open_from_rank = 2 WHERE finding_kind = 'compliance';" >/dev/null
echo "tasks open by themselves from high upward, 1 client:  $(many d13-arrive 1 3)"
vac task task_item
echo "tasks open by themselves from high upward, 8 clients: $(many d13-arrive 8 3)"
echo "  after: $(state)"
echo "  keys with more than one task that takes new findings: $(one "SELECT count(*) FROM (SELECT 1 FROM m9.task WHERE accepts_findings AND state IN ('open', 'in-progress', 'pending-confirmation') GROUP BY finding_kind, subject_id, zone_id, grouped_group_id HAVING count(*) > 1) d")"
echo "  tasks and the keys of the findings in them: $(one "SELECT (SELECT count(*) FROM m9.task) || ' tasks, ' || (SELECT count(*) FROM (SELECT DISTINCT k.subject_id, k.zone_id, k.grouped_group_id FROM m9.task k) d) || ' keys'")"
echo "  findings by task: $(one "SELECT 'largest ' || max(finding_count) || ', on average ' || round(avg(finding_count), 1) FROM m9.task")"
echo "  the numbers of every task against its rows: $(one "$DIFFER")"

echo "== 6. findings are resolved (one a transaction)"
ARRIVED=$(one "SELECT last_value FROM m9.arrival_seq")
owner "UPDATE m9.finding f SET state = 'resolved', resolved_at = now(), version = version + 1 FROM m9.arrival a WHERE a.finding_id = f.id AND a.n <= $ARRIVED;" >/dev/null
printf "$JOB""SELECT m9.sync_finding((SELECT finding_id FROM m9.arrival WHERE n = (SELECT nextval('m9.resolve_seq')) AND n <= $ARRIVED));\nCOMMIT;\n" > gen/d13-resolve.sql
echo "resolved in core, of the ones that arrived: $ARRIVED"
echo "1 client:  $(many d13-resolve 1 3)"
echo "8 clients: $(many d13-resolve 8 3)"
echo "the rest of them in one transaction: $(timed "BEGIN; SET LOCAL ROLE m9_module; SELECT set_config('app.zones', zones, true) IS NOT NULL FROM m9.caller WHERE name = 'all'; SELECT count(*) FILTER (WHERE r <> 'nothing') FROM (SELECT m9.sync_finding(finding_id) AS r FROM m9.arrival WHERE n <= $ARRIVED) d; COMMIT;")"
echo "  after: $(state)"
echo "  tasks closed because none of their findings is left: $(one "SELECT count(*) FROM m9.task WHERE close_reason = 'no-open-findings'")"
echo "  the numbers of every task against its rows: $(one "$DIFFER")"

echo "== 7. every waiting finding from high upward gets a task (the job, 5,000 findings a transaction)"
T0=$(date +%s.%N); N=0
while :; do
  r=$(run "BEGIN; SET LOCAL ROLE m9_module; SELECT set_config('app.zones', zones, true) IS NOT NULL FROM m9.caller WHERE name = 'all'; SELECT opened + joined FROM m9.open_batch(ARRAY(SELECT finding_id FROM m9.tracked_finding WHERE task_id IS NULL AND severity_rank <= 2 ORDER BY subject_id, zone_id LIMIT 5000), 'job'); COMMIT;")
  case $r in ''|*[!0-9]*) echo "stopped: $r"; break;; esac
  [ "$r" -gt 0 ] || break; N=$((N + r)); [ "$N" -gt 5000 ] || vac task task_item
done
echo "$N findings placed in $(awk -v a="$T0" -v b="$(date +%s.%N)" 'BEGIN{printf "%.1f", b - a}') s"
vac tracked_finding task task_item
echo "  after: $(state)"
echo "  findings by task: $(one "SELECT 'largest ' || max(open_finding_count) || ', on average ' || round(avg(open_finding_count), 1) || ', tasks with one finding ' || count(*) FILTER (WHERE open_finding_count = 1) FROM m9.task WHERE state = 'open'")"
echo "  had the zone of the key been the zone three levels up (30 of them): $(one "SELECT count(*) || ' tasks' FROM (SELECT DISTINCT t.subject_id, z.parent_id, k.grouped_group_id FROM m9.tracked_finding t JOIN m9.task k ON k.id = t.task_id JOIN m9.zone z ON z.id = t.zone_id) d")"
echo "  sizes: $(one "SELECT 'tasks ' || pg_size_pretty(pg_total_relation_size('m9.task')) || ', their rows ' || pg_size_pretty(pg_total_relation_size('m9.task_item')) || ', findings ' || pg_size_pretty(pg_total_relation_size('m9.tracked_finding'))")"

echo "== 8. tasks reported as done: which findings were seen again in data taken after the report"
owner "
UPDATE m9.task SET state = 'pending-confirmation', reported_done_at = now() - interval '4 hours' WHERE id IN (SELECT id FROM m9.task WHERE state = 'open' ORDER BY id LIMIT 2000);
UPDATE m9.finding f SET source_observed_at = now(), last_seen_at = now() FROM m9.task_item i JOIN m9.task k ON k.id = i.task_id
WHERE i.finding_id = f.id AND k.state = 'pending-confirmation' AND hashtext(k.id::text) % 4 = 0;" >/dev/null
SEEN="SELECT k.id, count(*) FROM m9.task k JOIN m9.task_item i ON i.task_id = k.id AND i.resolved_at IS NULL AND i.released_at IS NULL JOIN m9.pub_finding f ON f.id = i.finding_id WHERE k.kind = 'finding' AND k.state = 'pending-confirmation' AND f.source_observed_at > k.reported_done_at GROUP BY 1"
printf "$JOB""SELECT count(*), sum(count) FROM ($SEEN) s;\nCOMMIT;\n" > gen/d13-seen.sql
echo "2,000 tasks wait: $(run "$AS 'all'; SELECT count(*) || ' tasks have ' || sum(count) || ' findings seen again' FROM ($SEEN) s; ROLLBACK;")"
echo "the pass that finds them: $(cell d13-seen)"
echo "a member of the group sees the rows of the tasks of the group, and no finding: $(run "BEGIN; SET LOCAL ROLE m9_module; SELECT set_config('app.groups', groups, true) IS NOT NULL FROM m9.group_caller WHERE name = 'member'; SELECT (SELECT count(*) FROM m9.task) || ' tasks, ' || (SELECT count(*) FROM m9.task_item) || ' rows of tasks, ' || (SELECT count(*) FROM m9.tracked_finding) || ' findings'; ROLLBACK;")"
echo "somebody in no group of a task: $(run "BEGIN; SET LOCAL ROLE m9_module; SELECT set_config('app.groups', groups, true) IS NOT NULL FROM m9.group_caller WHERE name = 'stranger'; SELECT (SELECT count(*) FROM m9.task) || ' tasks, ' || (SELECT count(*) FROM m9.task_item) || ' rows of tasks'; ROLLBACK;")"
TK=$(one "SELECT id FROM m9.task WHERE state = 'open' AND assignee_group_id = (SELECT id FROM m9.assignee_group WHERE n = 2) ORDER BY open_finding_count DESC, id LIMIT 1")
printf "BEGIN;\nSET LOCAL ROLE m9_module;\nSELECT set_config('app.groups', groups, true) FROM m9.group_caller WHERE name = 'member';\nSELECT i.* FROM m9.task_item i WHERE i.task_id = '$TK' AND i.released_at IS NULL ORDER BY i.due_at, i.id LIMIT 51;\nCOMMIT;\n" > gen/d13-items.sql
echo "the rows of one task ($(one "SELECT open_finding_count FROM m9.task WHERE id = '$TK'") findings), asked by a member of its group: $(cell d13-items)"

echo "== 9. comparing the two sides (the job; nothing differs, then 1,000 differ)"
MISSING="SELECT count(*) FROM m9.pub_finding f WHERE f.state = 'open' AND NOT EXISTS (SELECT 1 FROM m9.tracked_finding t WHERE t.finding_id = f.id)"
STALE="SELECT count(*) FROM m9.tracked_finding t LEFT JOIN m9.pub_finding f ON f.id = t.finding_id WHERE f.id IS NULL OR f.state <> 'open' OR f.zone_id <> t.zone_id OR f.version <> t.finding_version"
printf "$JOB""$MISSING;\nCOMMIT;\n" > gen/d13-missing.sql
printf "$JOB""$STALE;\nCOMMIT;\n" > gen/d13-stale.sql
# the arrivals nobody handled in section 5 are open findings without a row: resolve them in core so that the sides agree
owner "UPDATE m9.finding f SET state = 'resolved', resolved_at = now() FROM m9.arrival a WHERE a.finding_id = f.id AND a.n > $ARRIVED;" >/dev/null
echo "open findings without a row: $(run "$AS 'all'; $MISSING; ROLLBACK;"), $(cell d13-missing)"
echo "rows whose finding is gone, resolved or changed: $(run "$AS 'all'; $STALE; ROLLBACK;"), $(cell d13-stale)"
owner "
UPDATE m9.finding SET state = 'resolved', resolved_at = now(), version = version + 1 WHERE id IN (SELECT finding_id FROM m9.tracked_finding ORDER BY finding_id LIMIT 500);
UPDATE m9.finding SET state = 'open', resolved_at = NULL, opened_at = now(), version = version + 1 WHERE id IN (SELECT finding_id FROM m9.arrival WHERE n > $ARRIVED ORDER BY n LIMIT 500);" >/dev/null
echo "after 500 were resolved and 500 opened without an event: $(run "$AS 'all'; SELECT ($MISSING) || ' without a row, ' || ($STALE) || ' rows out of date'; ROLLBACK;")"
echo "bringing the 1,000 in line, one statement: $(timed "BEGIN; SET LOCAL ROLE m9_module; SELECT set_config('app.zones', zones, true) IS NOT NULL FROM m9.caller WHERE name = 'all'; SELECT count(m9.sync_finding(id)) FROM (SELECT f.id FROM m9.pub_finding f WHERE f.state = 'open' AND NOT EXISTS (SELECT 1 FROM m9.tracked_finding t WHERE t.finding_id = f.id) UNION ALL SELECT t.finding_id FROM m9.tracked_finding t LEFT JOIN m9.pub_finding f ON f.id = t.finding_id WHERE f.id IS NULL OR f.state <> 'open' OR f.zone_id <> t.zone_id OR f.version <> t.finding_version) d; COMMIT;")"
echo "then: $(run "$AS 'all'; SELECT ($MISSING) || ' without a row, ' || ($STALE) || ' rows out of date'; ROLLBACK;")"

echo "== 10. the lists once half of the findings are in tasks"
vac tracked_finding
echo "$(state)"
lists d13b tracked_finding

echo "== 11. ten times the findings (1,200,000 rows, the same 400 zones)"
owner "
CREATE TABLE m9.tracked_big (LIKE m9.tracked_finding INCLUDING DEFAULTS INCLUDING CONSTRAINTS);
INSERT INTO m9.tracked_big SELECT uuidv7(), finding_kind, zone_id, asset_id, subject_kind, subject_id, title, severity_rank, severity_source,
  first_seen_at, counted_from_at, due_at + make_interval(secs => g), due_days, grace_days, due_policy_id, CASE WHEN g < 5 THEN task_id END, finding_version
FROM m9.tracked_finding CROSS JOIN generate_series(0, 9) g;
ALTER TABLE m9.tracked_big ADD PRIMARY KEY (finding_id);
CREATE INDEX tracked_big_pool_due_idx ON m9.tracked_big (due_at, finding_id) WHERE task_id IS NULL;
CREATE INDEX tracked_big_zone_pool_due_idx ON m9.tracked_big (zone_id, due_at, finding_id) WHERE task_id IS NULL;
CREATE INDEX tracked_big_pool_severity_idx ON m9.tracked_big (severity_rank, due_at, finding_id) WHERE task_id IS NULL;
CREATE INDEX tracked_big_zone_pool_severity_idx ON m9.tracked_big (zone_id, severity_rank, due_at, finding_id) WHERE task_id IS NULL;
CREATE INDEX tracked_big_due_idx ON m9.tracked_big (due_at, finding_id);
CREATE INDEX tracked_big_zone_due_idx ON m9.tracked_big (zone_id, due_at, finding_id);
CREATE INDEX tracked_big_subject_idx ON m9.tracked_big (subject_id, zone_id, due_at, finding_id);
CREATE INDEX tracked_big_task_id_idx ON m9.tracked_big (task_id) WHERE task_id IS NOT NULL;
ALTER TABLE m9.tracked_big ENABLE ROW LEVEL SECURITY;
CREATE POLICY in_scope ON m9.tracked_big USING (zone_id = ANY ((SELECT string_to_array(current_setting('app.zones', true), ',')::uuid[])::uuid[]));
GRANT SELECT ON m9.tracked_big TO m9_module;" >/dev/null
vac tracked_big
echo "rows: $(one "SELECT count(*) || ', ' || count(*) FILTER (WHERE task_id IS NULL) || ' without a task; ' || pg_size_pretty(pg_table_size('m9.tracked_big')) || ' table, ' || pg_size_pretty(pg_indexes_size('m9.tracked_big')) || ' indexes' FROM m9.tracked_big")"
lists d13c tracked_big
