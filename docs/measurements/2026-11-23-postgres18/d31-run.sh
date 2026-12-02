#!/usr/bin/env bash
# D31 (FEAT-0042): the counts of the findings the task module tracks (run d20-run.sh first; the setup copies its rows).
# Asked: countTrackedFindings counts to the end. With 2.5 million tracked findings, how long do the counts two widgets
# ask for take (no task yet, by severity and by zone; muted, by severity) for a caller with 1, 20, 100 and every zone
# in scope, counted from the rows and read from numbers kept for a zone, a kind, a severity, with or without a task
# and a disposition? What do the kept numbers cost the writers: 20,000 findings changed one statement each (the way a
# subscriber follows events) and in one statement, findings that arrive and are resolved, a task that takes 200, a
# change that touches nothing counted. Three ways to keep the numbers are tried beside no trigger at all: the
# statement that changes a finding writes them ("direct"), the same after taking the one lock FEAT-0033 uses
# ("direct + lock"), and the statement only notes its differences and the transaction writes them once when it
# commits ("at commit"). And writers at the same time: 1, 2 and 4 connections, one change a transaction, five changes
# a transaction, and a batch of 500 changes a transaction, a statement each (a subscriber takes its events 500 at a
# time, FEAT-0005), once with every connection on findings of its own and once with findings picked anywhere, so that
# two batches can meet on a finding: how many transactions a second, how many end in a deadlock, and whether the kept
# numbers still agree with a count.
# One client for the reads, 3 s per cell after 1 s that is not counted. Part 2 writes inside transactions that are
# rolled back after a CHECKPOINT. Part 3 commits its changes (it flips dispositions back and forth in the tables of
# this measurement only) and comes last.
# DEADLOCK_LOG=<the server's log file>: part 3 also says what each deadlock was about, read from that file as the
# OS user of lib.sh. Without it only the number of failed transactions is printed.
set -euo pipefail
cd "$(dirname "$0")"; . ./lib.sh; mkdir -p gen
part() { case " ${PARTS:-0 1 2 3} " in *" $1 "*) return 0 ;; *) return 1 ;; esac; }
one() { psqlm "-At -c \"$1\""; }
sql() { # stops the script when the statement fails, so that no line is printed for work that was not done
  local out; printf 'SET client_min_messages = warning;\n%s\n' "$1" > "$STAGE/run.sql"; chmod a+r "$STAGE/run.sql"
  out=$(psqlm "-At -f $STAGE/run.sql") || { echo "a statement failed: see the error above" >&2; exit 1; }
  printf '%s\n' "$out" | grep -v -e '^SET$' -e '^DO$' -e '^COMMIT$' -e '^BEGIN$' -e '^ROLLBACK$' -e '^CHECKPOINT$' -e '^ALTER TABLE$' -e '^$' || true
}
[ "${SKIP_SETUP:-0}" = 1 ] || psqlf d31-setup.sql >/dev/null 2>&1
scope() { echo "BEGIN; SET LOCAL ROLE m16_module; SELECT set_config('app.zones', (SELECT zones FROM m16.scope_set WHERE n = $1), true) IS NOT NULL;"; }
mk() { printf '%s\n%s\nCOMMIT;\n' "$(scope "$1" | sed 's/; /;\n/g')" "$2" > gen/d31-cell.sql; }
cell() { bench gen/d31-cell.sql 1 "${SECS:-3}" | sed 's/.* tps, //; s/ ms//'; }
row() { local out="" n; for n in 1 20 100 1000; do mk "$n" "$2"; SECS=1 cell >/dev/null; out="$out $(printf '%9s' "$(cell)")"; done; printf '%-66s%s\n' "$1" "$out"; }
T=m31.tracked_finding; K=m31.zone_tracked_count; P=m31.tracked_count_pending
ON_DIRECT="ALTER TABLE $T ENABLE TRIGGER tracked_count_ins; ALTER TABLE $T ENABLE TRIGGER tracked_count_upd; ALTER TABLE $T ENABLE TRIGGER tracked_count_del;"
ON_COMMIT="ALTER TABLE $T ENABLE TRIGGER tracked_note_ins; ALTER TABLE $T ENABLE TRIGGER tracked_note_upd; ALTER TABLE $T ENABLE TRIGGER tracked_note_del;"
WRONG="SELECT count(*) FROM (SELECT zone_id, finding_kind, severity_rank, task_id IS NOT NULL AS has_task, disposition, count(*) AS c FROM $T GROUP BY 1, 2, 3, 4, 5) a
       FULL JOIN (SELECT * FROM $K WHERE open_count <> 0) k USING (zone_id, finding_kind, severity_rank, has_task, disposition) WHERE a.c IS DISTINCT FROM k.open_count"

if part 0; then
echo "== 0. the data"
echo "tracked findings: $(one "SELECT count(*) FROM $T"); in a task: $(one "SELECT count(*) FROM $T WHERE task_id IS NOT NULL"); by disposition: $(one "SELECT string_agg(disposition || ' ' || c, ', ' ORDER BY disposition) FROM (SELECT disposition, count(*) c FROM $T GROUP BY 1) x"); by kind: $(one "SELECT string_agg(finding_kind || ' ' || c, ', ' ORDER BY finding_kind) FROM (SELECT finding_kind, count(*) c FROM $T GROUP BY 1) x")"
echo "table $(one "SELECT pg_size_pretty(pg_table_size('$T'))"), its indexes $(one "SELECT pg_size_pretty(pg_indexes_size('$T'))")"
echo "kept numbers: $(one "SELECT count(*) FROM $K") rows, table and index $(one "SELECT pg_size_pretty(pg_total_relation_size('$K'))"); they differ from a count in $(one "$WRONG") rows"
sql "BEGIN ISOLATION LEVEL REPEATABLE READ; CREATE TEMP TABLE w ON COMMIT DROP AS SELECT clock_timestamp() AS t0; CREATE TEMP TABLE x ON COMMIT DROP AS $WRONG;
SELECT 'comparing every kept number with a count, in one snapshot, nothing locked: ' || round(extract(epoch FROM clock_timestamp() - t0) * 1000) || ' ms' FROM w; COMMIT;" | grep comparing
echo "no task yet, under no exception, not muted: $(one "SELECT count(*) FROM $T WHERE task_id IS NULL AND disposition = 'none'"); muted: $(one "SELECT count(*) FROM $T WHERE disposition = 'muted'")"
fi

if part 1; then
echo
echo "== 1. the counts, from the rows and from the kept numbers (ms per transaction)"
printf '%-66s %9s %9s %9s %9s\n' "zones in scope" "1" "20" "100" "1,000"
POOL="task_id IS NULL AND disposition = 'none'"; KPOOL="NOT has_task AND disposition = 'none'"
row "no task yet, how many: rows" "SELECT count(*) FROM $T WHERE $POOL;"
row "no task yet, how many: kept" "SELECT coalesce(sum(open_count), 0) FROM $K WHERE $KPOOL;"
row "no task yet, by severity: rows" "SELECT severity_rank, count(*) FROM $T WHERE $POOL GROUP BY 1;"
row "no task yet, by severity: kept" "SELECT severity_rank, sum(open_count) FROM $K WHERE $KPOOL GROUP BY 1 HAVING sum(open_count) > 0;"
row "no task yet, the ten zones with the most: rows" "SELECT zone_id, count(*) FROM $T WHERE $POOL GROUP BY 1 ORDER BY 2 DESC, 1 LIMIT 10;"
row "no task yet, the ten zones with the most: kept" "SELECT zone_id, sum(open_count) FROM $K WHERE $KPOOL GROUP BY 1 HAVING sum(open_count) > 0 ORDER BY 2 DESC, 1 LIMIT 10;"
row "muted, by severity: rows" "SELECT severity_rank, count(*) FROM $T WHERE disposition = 'muted' GROUP BY 1;"
row "muted, by severity: kept" "SELECT severity_rank, sum(open_count) FROM $K WHERE disposition = 'muted' GROUP BY 1 HAVING sum(open_count) > 0;"
row "every tracked finding, by severity: rows" "SELECT severity_rank, count(*) FROM $T GROUP BY 1;"
row "every tracked finding, by severity: kept" "SELECT severity_rank, sum(open_count) FROM $K GROUP BY 1 HAVING sum(open_count) > 0;"
row "compliance findings with no task yet, by severity: rows" "SELECT severity_rank, count(*) FROM $T WHERE $POOL AND finding_kind = 'compliance' GROUP BY 1;"
row "compliance findings with no task yet, by severity: kept" "SELECT severity_rank, sum(open_count) FROM $K WHERE $KPOOL AND finding_kind = 'compliance' GROUP BY 1 HAVING sum(open_count) > 0;"
echo "the plan of 'no task yet, by severity: rows' with every zone in scope:"
sql "$(scope 1000) EXPLAIN (ANALYZE, BUFFERS, COSTS OFF, TIMING OFF) SELECT severity_rank, count(*) FROM $T WHERE $POOL GROUP BY 1; ROLLBACK;" | grep -E 'Scan|Aggregate|Gather|Execution|Heap Fetches|Buffers' | sed 's/^ *//; s/^-> *//; s/ (actual.*//' | head -8 | paste -sd'|' | sed 's/|/ | /g; s/^/   /'
echo "the two ways give the same numbers: $(one "SELECT (SELECT count(*) FROM $T WHERE $POOL) = (SELECT sum(open_count) FROM $K WHERE $KPOOL)")"
fi

if part 2; then
echo
echo "== 2. what the kept numbers cost a writer (one transaction each, rolled back; ms and WAL)"
lsn() { echo "pg_current_wal_insert_lsn()"; }
write() { # write <label> <statements>: no trigger, direct, direct + lock, at commit
  local out="" mode pre post
  for mode in off on lock commit; do
    post=""
    case $mode in off) pre="" ;; on) pre="$ON_DIRECT" ;; lock) pre="$ON_DIRECT SET LOCAL m31.queue = 'on';" ;;
      # the transaction is rolled back, so what the commit would do is asked for before the clock is read
      commit) pre="$ON_COMMIT"; post="SET CONSTRAINTS ALL IMMEDIATE;" ;; esac
    sql "CHECKPOINT;" >/dev/null
    out="$out $(printf '%19s' "$(sql "BEGIN;
$pre
CREATE TEMP TABLE w ON COMMIT DROP AS SELECT $(lsn) AS l0, clock_timestamp() AS t0;
$2
$post
SELECT round(extract(epoch FROM clock_timestamp() - t0) * 1000) || ' ms ' || pg_size_pretty(pg_wal_lsn_diff($(lsn), l0)) FROM w;
ROLLBACK;" | tail -1)")"
  done
  printf '%-52s%s\n' "$1" "$out"
}
printf '%-52s %19s %19s %19s %19s\n' "" "no trigger" "direct" "direct + lock" "at commit"
PICK="SELECT finding_id FROM $T WHERE task_id IS NULL AND disposition = 'none' AND n % 100 = 7 ORDER BY n LIMIT 20000"
write "20,000 findings muted, a statement each" "DO \$\$ DECLARE v_id uuid; BEGIN FOR v_id IN $PICK LOOP
    UPDATE $T SET disposition = 'muted', updated_at = now(), version = version + 1 WHERE finding_id = v_id; END LOOP; END \$\$;"
write "20,000 findings muted, one statement" "UPDATE $T SET disposition = 'muted', updated_at = now(), version = version + 1 WHERE finding_id IN ($PICK);"
write "20,000 findings arrive, a statement each" "DO \$\$ DECLARE r $T; BEGIN FOR r IN SELECT * FROM $T WHERE n % 100 = 7 ORDER BY n LIMIT 20000 LOOP
    r.finding_id := uuidv7(); r.n := r.n + 10000000; r.task_id := NULL; r.disposition := 'none'; INSERT INTO $T VALUES (r.*); END LOOP; END \$\$;"
write "20,000 findings resolved, a statement each" "DO \$\$ DECLARE v_id uuid; BEGIN FOR v_id IN SELECT finding_id FROM $T WHERE n % 100 = 7 ORDER BY n LIMIT 20000 LOOP
    DELETE FROM $T WHERE finding_id = v_id; END LOOP; END \$\$;"
write "a task takes 200 findings, one statement" "UPDATE $T SET task_id = '00000000-0000-7000-8000-00000000d031', updated_at = now(), version = version + 1
    WHERE finding_id IN (SELECT finding_id FROM $T WHERE task_id IS NULL AND disposition = 'none' AND n % 100 = 7 ORDER BY n LIMIT 200);"
write "20,000 due dates worked out again, one statement" "UPDATE $T SET due_at = due_at + interval '1 day', updated_at = now(), version = version + 1 WHERE finding_id IN ($PICK);"
write "20,000 due dates worked out again, a statement each" "DO \$\$ DECLARE v_id uuid; BEGIN FOR v_id IN $PICK LOOP
    UPDATE $T SET due_at = due_at + interval '1 day', updated_at = now(), version = version + 1 WHERE finding_id = v_id; END LOOP; END \$\$;"
sql "CHECKPOINT;" >/dev/null
printf '%-52s %19s %19s\n' "the same in one statement, old and new rows joined" "" "$(sql "BEGIN;
$ON_DIRECT SET LOCAL m31.pairwise = 'on';
CREATE TEMP TABLE w ON COMMIT DROP AS SELECT $(lsn) AS l0, clock_timestamp() AS t0;
UPDATE $T SET due_at = due_at + interval '1 day', updated_at = now(), version = version + 1 WHERE finding_id IN ($PICK);
SELECT round(extract(epoch FROM clock_timestamp() - t0) * 1000) || ' ms ' || pg_size_pretty(pg_wal_lsn_diff($(lsn), l0)) FROM w;
ROLLBACK;" | tail -1)"
echo "after the rollbacks the kept numbers differ from a count in $(one "$WRONG") rows; notes left: $(one "SELECT count(*) FROM $P")"
sql "VACUUM (ANALYZE) $T; VACUUM $K; VACUUM $P;" >/dev/null
fi

if part 3; then
echo
echo "== 3. writers at the same time (10 s each; every change is committed; 'failed' is a transaction ended by a deadlock)"
N=$(one "SELECT max(n) FROM $T")
SET_TO="SET disposition = CASE disposition WHEN 'none' THEN 'muted' ELSE 'none' END, updated_at = now(), version = version + 1"
script() { # script <shape: one, five, apart or anywhere> <lock: on or off>
  { local i k pick
    case $1 in one) k=1 ;; five) k=5 ;; *) k=0 ;; esac
    for i in $(seq 1 $k); do printf '\\set n%s random(1, %s)\n' "$i" "$N"; done
    printf 'BEGIN;\n'; [ "$2" = on ] && printf "SET LOCAL m31.queue = 'on';\n"
    for i in $(seq 1 $k); do echo "UPDATE $T $SET_TO WHERE n = :n$i;"; done
    if [ "$k" = 0 ]; then
      # apart: a connection only takes findings whose number leaves its own remainder; anywhere: any finding
      if [ "$1" = apart ]; then pick="1 + :client_id + 4 * floor(random() * $((N / 4 - 1)))::int"; else pick="1 + floor(random() * $N)::int"; fi
      echo "DO \$\$ DECLARE v int; BEGIN FOR i IN 1..500 LOOP v := $pick; UPDATE $T $SET_TO WHERE n = v; END LOOP; END \$\$;"
    fi
    printf 'COMMIT;\n'; } > gen/d31-writer.sql
  cp gen/d31-writer.sql "$STAGE/"; chmod a+r "$STAGE/d31-writer.sql"
}
deadlocks() { # deadlocks <since>: what the deadlocks the server logged since then were about
  [ -n "${DEADLOCK_LOG:-}" ] || return 0
  as_pg "awk -v t0='$1' '
    / ERROR:  deadlock detected/ { on = ((\$1 \" \" \$2) >= t0); lock = 0; kept = 0; note = 0; row = 0; next }
    on && /advisory lock/ { lock = 1 }
    on && /relation \"zone_tracked_count\"/ { kept = 1 }
    on && /relation \"tracked_count_pending\"/ { note = 1 }
    on && /relation \"tracked_finding\"/ { row = 1 }
    on && / STATEMENT:/ { if (lock) a++; else if (kept) b++; else if (note) c++; else if (row) d++; else e++; on = 0 }
    END { if (a + b + c + d + e > 0) printf \"    the deadlocks in the server log: the kept numbers %d, the lock and a finding %d, the notes %d, two findings %d, other %d\\n\", b, a, c, d, e }' $DEADLOCK_LOG"
}
run() { # run <shape> <way: off, on, lock or commit> <label>
  local out c line="" t0
  case $2 in off) sql "ALTER TABLE $T DISABLE TRIGGER USER;" ;; on | lock) sql "ALTER TABLE $T DISABLE TRIGGER USER; $ON_DIRECT" ;;
    commit) sql "ALTER TABLE $T DISABLE TRIGGER USER; $ON_COMMIT" ;; esac >/dev/null
  script "$1" "$([ "$2" = lock ] && echo on || echo off)"
  t0=$(one "SELECT to_char(clock_timestamp() AT TIME ZONE current_setting('log_timezone'), 'YYYY-MM-DD HH24:MI:SS.MS')")
  for c in 1 2 4; do
    out=$(as_pg "$PGBIN/pgbench -n -p $PGPORT -U $PGSUPER -f $STAGE/d31-writer.sql -c $c -j $c -T 10 --max-tries=1 $MDB" 2>&1)
    line="$line $(printf '%7s tps, %4s failed' "$(echo "$out" | awk '/^tps = /{printf ($3 < 100 ? "%.1f" : "%.0f"), $3}')" "$(echo "$out" | awk -F'[: (]+' '/number of failed transactions/{print $5}')")"
  done
  if [ "$2" = off ]; then sql "TRUNCATE $K; INSERT INTO $K SELECT zone_id, finding_kind, severity_rank, task_id IS NOT NULL, disposition, count(*) FROM $T GROUP BY 1, 2, 3, 4, 5;" >/dev/null
  else line="$line; kept numbers that differ from a count: $(one "$WRONG"), notes left: $(one "SELECT count(*) FROM $P")"; fi
  printf '%-46s%s\n' "$3" "$line"
  deadlocks "$t0"
}
printf '%-46s %24s %24s %24s\n' "connections" "1" "2" "4"
for shape in one five apart anywhere; do
  case $shape in one) what="one change a transaction" ;; five) what="five changes a transaction" ;;
    apart) what="batch of 500, findings apart" ;; anywhere) what="batch of 500, findings anywhere" ;; esac
  run $shape off "$what: no trigger"
  run $shape on "$what: direct"
  run $shape lock "$what: direct + lock"
  run $shape commit "$what: at commit"
done
sql "ALTER TABLE $T DISABLE TRIGGER USER; VACUUM (ANALYZE) $T; VACUUM (ANALYZE) $K; VACUUM $P;" >/dev/null
echo "at the end: tracked findings $(one "SELECT count(*) FROM $T"); kept numbers that differ from a count: $(one "$WRONG"); notes left: $(one "SELECT count(*) FROM $P")"
fi
