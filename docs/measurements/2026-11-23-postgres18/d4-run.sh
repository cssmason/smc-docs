#!/usr/bin/env bash
# D4 (MODEL-Q06, MODEL-Q07): an outbox with one delivery row per subscriber, read with FOR UPDATE SKIP LOCKED by
# several processes; against "each subscriber remembers the number it read to".
# PARTS chooses what runs (default: all six), e.g. PARTS="1 2" ./d4-run.sh
set -euo pipefail
cd "$(dirname "$0")"; . ./lib.sh; mkdir -p gen
run() { printf '%s\n' "$1" > "$STAGE/run.sql"; chmod a+r "$STAGE/run.sql"; psqlm "-At -f $STAGE/run.sql"; }
stage() { cp "$1" "$STAGE/"; chmod a+r "$STAGE/$(basename "$1")"; echo "$STAGE/$(basename "$1")"; }
pgb() { as_pg "$PGBIN/pgbench -n -p $PGPORT -U $PGSUPER $* $MDB" >/dev/null 2>&1; }   # pgbench, output dropped
psqlf d4-setup.sql >/dev/null 2>&1

printf '\\set n random(1, 2000)\nUPDATE m4.thing SET version = version + 1 WHERE n = :n;\n' > gen/ob-none.sql
for k in 0 1 3 5; do
  printf "\\\\set n random(1, 2000)\nWITH u AS (UPDATE m4.thing SET version = version + 1 WHERE n = :n RETURNING id, version)\nSELECT m4.publish('e%s', 'thing', u.id, u.version, jsonb_build_object('id', u.id, 'version', u.version)) FROM u;\n" "$k" > gen/ob-e$k.sql
done
for fn in poll poll_delete; do
  for s in s1 s2 s3; do printf "SELECT m4.%s('%s', 100);\n" "$fn" "$s" > gen/$fn-$s.sql; done
done
# a poll loop as a subscriber would run it: sleep only when the batch was not full
for s in s1 s2 s3; do printf "SELECT m4.poll_delete('%s', 100) AS got \\\\gset\n\\\\if :got < 100\n\\\\sleep 100 ms\n\\\\endif\n" "$s" > gen/loop-$s.sql; done

fill() { # fill <event name> <events>: events waiting, written in bulk
  run "TRUNCATE m4.outbox_event, m4.outbox_delivery, m4.applied, m4.projection, m4.seen RESTART IDENTITY;
INSERT INTO m4.outbox_event (name, entity_kind, entity_id, entity_version, payload)
  SELECT '$1', 'thing', t.id, g, jsonb_build_object('id', t.id, 'version', g) FROM generate_series(1, $2) g JOIN m4.thing t ON t.n = 1 + (g % 2000);
INSERT INTO m4.outbox_delivery (event_id, subscriber) SELECT e.id, s.subscriber FROM m4.outbox_event e JOIN m4.subscription s ON s.event_name = e.name;
VACUUM (ANALYZE) m4.outbox_event; VACUUM (ANALYZE) m4.outbox_delivery;" >/dev/null
}

part1() {
  echo "== 1. what writing costs: change one row; the same plus its event; plus one delivery row per subscriber. Three 3 s runs per cell: the middle one (lowest to highest), transactions per second"
  med3() { for i in 1 2 3; do bench "$1" "$2" 3; done | awk '{print $1}' | sort -n | paste -sd' ' | awk '{printf "%d (%d-%d)", $2, $1, $3}'; }
  printf '%-8s | %-21s | %-21s | %-21s | %-21s | %-21s\n' clients "no event" "event only" "1 subscriber" "3 subscribers" "5 subscribers"
  for c in 1 4 8; do
    printf '%-8s | %-21s | %-21s | %-21s | %-21s | %-21s\n' "$c" "$(med3 gen/ob-none.sql $c)" "$(med3 gen/ob-e0.sql $c)" "$(med3 gen/ob-e1.sql $c)" "$(med3 gen/ob-e3.sql $c)" "$(med3 gen/ob-e5.sql $c)"
  done
}

drain() { # drain <poll function> <processes> <polls to run first, followed by ANALYZE; 0 = none>
  local fn=$1 p=$2 prime=$3
  fill e3 300000
  if [ "$prime" -gt 0 ]; then
    run "SELECT count(m4.$fn('s1', 100)) FROM generate_series(1, $prime); ANALYZE m4.outbox_delivery; TRUNCATE m4.applied;" >/dev/null
  fi
  pgb "-f $(stage gen/$fn-s1.sql) -c $p -j $p -t $(( (3000 - prime) / p + 3 ))"
  echo "$p process(es): $(run "SELECT round(count(*) / extract(epoch FROM max(at) - min(at))) || ' deliveries per second (' || count(*) || ' in ' || round(extract(epoch FROM max(at) - min(at))::numeric, 1) || ' s), ' || count(DISTINCT poller) || ' took part, ' || (count(*) - count(DISTINCT event_id)) || ' handled twice' FROM m4.applied WHERE subscriber = 's1'"), $(run "SELECT count(*) FROM m4.outbox_delivery WHERE subscriber = 's1' AND status = 'pending'") still waiting"
}
all_three() { # all_three <poll function>: the three subscribers at once, four processes each, until nothing waits
  local fn=$1
  fill e3 300000
  for s in s1 s2 s3; do pgb "-f $(stage gen/$fn-$s.sql) -c 4 -j 4 -t 753" & done; wait
  echo "three subscribers at once, 4 processes each: $(run "SELECT count(*) FROM m4.applied") of 900000 handled in $(run "SELECT round(extract(epoch FROM max(at) - min(at))::numeric, 1) FROM m4.applied") s, $(run "SELECT count(*) - count(DISTINCT (subscriber, event_id)) FROM m4.applied") handled twice, $(run "SELECT count(*) FROM m4.outbox_delivery WHERE status = 'pending'") still waiting; $(run "SELECT count(*) FILTER (WHERE p.version = m.v) || ' of ' || count(*) || ' rows at the last version' FROM m4.projection p JOIN (SELECT entity_id, max(entity_version) v FROM m4.outbox_event GROUP BY 1) m USING (entity_id)"); delivery table $(run "SELECT pg_size_pretty(pg_table_size('m4.outbox_delivery')) || ', its indexes ' || pg_size_pretty(pg_indexes_size('m4.outbox_delivery'))")"
}
part2() {
  echo "== 2. how fast waiting deliveries are handled: 300,000 waiting for one subscriber (900,000 rows for three), batches of 100, until none waits. A fresh load before every row"
  echo "-- a finished delivery is deleted"
  for p in 1 2 4; do drain poll_delete $p 0; done
  all_three poll_delete
  echo "-- a finished delivery is kept and marked done; statistics as the load left them (every row waiting)"
  for p in 1 2 4; do drain poll $p 0; done
  all_three poll
  echo "-- the same, with ANALYZE run once 30,000 of the 300,000 were done"
  for p in 1 2 4; do drain poll $p 300; done
}

part3() {
  echo "== 3. one process, 3,000 polls of 100 after a bulk load: where the time of a poll goes, per 500 polls (ms)"
  scans() { run "SELECT (SELECT idx_scan FROM pg_stat_user_indexes WHERE indexrelname = 'outbox_delivery_pending') || ' ' || (SELECT idx_scan FROM pg_stat_user_indexes WHERE indexrelname = 'outbox_delivery_pkey')"; }
  local d before after label bp bk claim
  for d in true false; do
    fill e3 300000
    run "TRUNCATE m4.timing;" >/dev/null
    printf "SELECT m4.poll_timed('s1', 100, %s);\n" "$d" > gen/timed.sql
    sleep 1; before=$(scans)
    pgb "-f $(stage gen/timed.sql) -c 1 -t 3000"
    sleep 1; after=$(scans)
    [ "$d" = false ] && label="kept and marked done" || label="deleted"
    echo "-- finished deliveries are $label"
    run "WITH t AS (SELECT *, (row_number() OVER (ORDER BY n) - 1) / 500 AS bucket FROM m4.timing)
SELECT 'take a batch:   ' || string_agg(to_char(c, 'FM990.00'), '  ' ORDER BY bucket) || E'\n' || 'handle it:      ' || string_agg(to_char(h, 'FM990.00'), '  ' ORDER BY bucket) || E'\n' || 'finish it:      ' || string_agg(to_char(f, 'FM990.00'), '  ' ORDER BY bucket)
FROM (SELECT bucket, avg(claim_ms) c, avg(handle_ms) h, avg(finish_ms) f FROM t GROUP BY bucket) x"
    set -- $before; bp=$1; bk=$2; set -- $after
    echo "index scans during the 3,000 polls: the index of waiting rows $(( $1 - bp )), the primary key $(( $2 - bk )) (finishing a batch takes one scan of the primary key per poll)"
  done
  fill e3 300000
  run "SELECT count(m4.poll('s1', 100)) FROM generate_series(1, 600);" >/dev/null
  claim="SELECT event_id FROM m4.outbox_delivery WHERE subscriber = 's1' AND status = 'pending' AND next_attempt_at <= now() ORDER BY event_id LIMIT 100 FOR UPDATE SKIP LOCKED"
  echo "the plan for taking a batch once 60,000 deliveries are marked done, statistics from before: $(run "EXPLAIN (COSTS OFF) $claim" | grep -o 'Index Scan using [a-z_]*')"
  run "ANALYZE m4.outbox_delivery;" >/dev/null
  echo "the same after ANALYZE:                                                                $(run "EXPLAIN (COSTS OFF) $claim" | grep -o 'Index Scan using [a-z_]*')"
}

part4() {
  echo "== 4. a poll that finds nothing, after 300,000 deliveries of one subscriber were handled and nothing cleaned up yet"
  local fn label
  for fn in poll_delete poll; do
    fill e1 300000
    run "ALTER TABLE m4.outbox_delivery SET (autovacuum_enabled = off);" >/dev/null
    # another session keeps an old snapshot open, as a long report or a stuck transaction would
    printf "SET application_name = 'holder';\nBEGIN ISOLATION LEVEL REPEATABLE READ;\nSELECT count(*) FROM m4.thing;\nSELECT pg_sleep(600);\n" > "$STAGE/holder.sql"; chmod a+r "$STAGE/holder.sql"
    as_pg "$PGBIN/psql -X -q -p $PGPORT -U $PGSUPER -d $MDB -f $STAGE/holder.sql" >/dev/null 2>&1 &
    sleep 1
    while [ "$(run "SELECT count(*) FROM m4.outbox_delivery WHERE status = 'pending'")" != 0 ]; do pgb "-f $(stage gen/$fn-s1.sql) -c 4 -j 4 -t 753"; done
    run "ANALYZE m4.outbox_delivery;" >/dev/null   # so that the poll below reads the index of waiting rows in both cases
    [ "$fn" = poll ] && label="kept and marked done" || label="deleted"
    echo "-- finished deliveries are $label"
    echo "while an older transaction is still open:   $(bench gen/$fn-s1.sql 1 3)"
    run "SELECT pg_terminate_backend(pid) FROM pg_stat_activity WHERE application_name = 'holder';" >/dev/null; wait || true; sleep 1
    echo "after it ended, first 3 s of polling:      $(bench gen/$fn-s1.sql 1 3)"
    echo "the next 3 s:                              $(bench gen/$fn-s1.sql 1 3)"
    run "VACUUM m4.outbox_delivery;" >/dev/null
    echo "after VACUUM:                              $(bench gen/$fn-s1.sql 1 3)"
    run "ALTER TABLE m4.outbox_delivery RESET (autovacuum_enabled);" >/dev/null
  done
}

part5() {
  echo "== 5. delay from the change to the subscriber having handled it: 3 subscribers, finished deliveries deleted, each process polls and sleeps 100 ms when the batch was not full. 20 s per row"
  printf '%-10s | %-10s | %-9s | %-9s | %-9s | %-9s | %-9s | %s\n' "changes/s" "processes" "events" "median" "p95" "p99" "max (ms)" "left waiting; handled twice; handled before an earlier event of the same row; rows at the last version"
  local rate p s
  for rate in 200 1000; do
    for p in 1 2; do
      run "TRUNCATE m4.outbox_event, m4.outbox_delivery, m4.applied, m4.projection RESTART IDENTITY;" >/dev/null
      for s in s1 s2 s3; do pgb "-f $(stage gen/loop-$s.sql) -c $p -j $p -T 23" & done
      sleep 1
      pgb "-f $(stage gen/ob-e3.sql) -c 4 -j 2 -T 20 --rate $rate"
      wait
      printf '%-10s | %-10s | %s\n' "$rate" "$p" "$(run "SELECT rpad(count(DISTINCT event_id)::text, 9) || ' | ' || rpad(round(percentile_cont(0.5) WITHIN GROUP (ORDER BY ms)::numeric, 1)::text, 9) || ' | ' || rpad(round(percentile_cont(0.95) WITHIN GROUP (ORDER BY ms)::numeric, 1)::text, 9) || ' | ' || rpad(round(percentile_cont(0.99) WITHIN GROUP (ORDER BY ms)::numeric, 1)::text, 9) || ' | ' || rpad(round(max(ms)::numeric, 1)::text, 9) FROM (SELECT a.event_id, extract(epoch FROM a.at - e.occurred_at) * 1000 AS ms FROM m4.applied a JOIN m4.outbox_event e ON e.id = a.event_id) d") | $(run "SELECT count(*) FROM m4.outbox_delivery WHERE status = 'pending'"); $(run "SELECT count(*) - count(DISTINCT (subscriber, event_id)) FROM m4.applied"); $(run "SELECT count(*) FROM (SELECT a.at, lag(a.at) OVER (PARTITION BY a.subscriber, e.entity_id ORDER BY e.entity_version) AS prev FROM m4.applied a JOIN m4.outbox_event e ON e.id = a.event_id) x WHERE at < prev") of $(run "SELECT count(*) FROM m4.applied"); $(run "SELECT count(*) FILTER (WHERE p.version = t.version) || ' of ' || count(*) FROM m4.projection p JOIN m4.thing t ON t.id = p.entity_id")"
    done
  done
}

part6() { ./d4-gap.sh; }

for part in ${PARTS:-1 2 3 4 5 6}; do "part$part"; done
