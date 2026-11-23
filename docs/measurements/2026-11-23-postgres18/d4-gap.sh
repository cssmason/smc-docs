#!/usr/bin/env bash
# D4, last part (MODEL-Q07): what "each subscriber remembers the number it read to" misses, and what the repair costs.
# Run after d4-setup.sql (d4-run.sh does that).
set -euo pipefail
cd "$(dirname "$0")"; . ./lib.sh; mkdir -p gen
run() { printf '%s\n' "$1" > "$STAGE/run.sql"; chmod a+r "$STAGE/run.sql"; psqlm "-At -f $STAGE/run.sql"; }
stage() { cp "$1" "$STAGE/"; chmod a+r "$STAGE/$(basename "$1")"; echo "$STAGE/$(basename "$1")"; }
pgb() { as_pg "$PGBIN/pgbench -n -p $PGPORT -U $PGSUPER $* $MDB" >/dev/null 2>&1; }
reset() { run "TRUNCATE m4.outbox_event, m4.outbox_delivery, m4.applied, m4.projection, m4.seen, m4.reader_offset RESTART IDENTITY;
INSERT INTO m4.reader_offset (subscriber) VALUES ('by-number'), ('by-transaction');" >/dev/null; }
one="WITH u AS (UPDATE m4.thing SET version = version + 1 WHERE n = %s RETURNING id, version) SELECT m4.publish('e1', 'thing', u.id, u.version, jsonb_build_object('id', u.id, 'version', u.version)) FROM u;"

echo "== 6. two transactions: the first takes event 1 and stays open 2 s, the second takes event 2 and ends at once"
reset
# shellcheck disable=SC2059
{ echo "BEGIN;"; printf "$one\n" 1; echo "SELECT pg_sleep(2);"; echo "COMMIT;"; } > "$STAGE/slow.sql"; chmod a+r "$STAGE/slow.sql"
as_pg "$PGBIN/psql -X -q -p $PGPORT -U $PGSUPER -d $MDB -f $STAGE/slow.sql" >/dev/null 2>&1 &
sleep 0.5
# shellcheck disable=SC2059
run "$(printf "$one" 2)" >/dev/null
sleep 0.3
echo "while the first is still open: by number reads $(run "SELECT m4.read_by_number('by-number', 'e1', 100)") event, by transaction reads $(run "SELECT m4.read_by_xid('by-transaction', 'e1', 100)"), the delivery rows give $(run "SELECT m4.poll('s1', 100)")"
wait; sleep 0.2
echo "after it ended:                by number reads $(run "SELECT m4.read_by_number('by-number', 'e1', 100)") event, by transaction reads $(run "SELECT m4.read_by_xid('by-transaction', 'e1', 100)"), the delivery rows give $(run "SELECT m4.poll('s1', 100)")"
echo "events seen: by number $(run "SELECT coalesce(string_agg(event_id::text, ',' ORDER BY event_id), 'none') FROM m4.seen WHERE subscriber = 'by-number'"); by transaction $(run "SELECT coalesce(string_agg(event_id::text, ',' ORDER BY event_id), 'none') FROM m4.seen WHERE subscriber = 'by-transaction'"); delivery rows $(run "SELECT coalesce(string_agg(event_id::text, ',' ORDER BY event_id), 'none') FROM m4.applied WHERE subscriber = 's1'")"

echo "== 7. the same under load: 8 writers for 5 s, the three readers polling without a pause; then each reads until nothing is left"
reset
printf "SELECT m4.read_by_number('by-number', 'e1', 500);\n" > gen/gap-number.sql
printf "SELECT m4.read_by_xid('by-transaction', 'e1', 500);\n" > gen/gap-xid.sql
printf "SELECT m4.poll('s1', 500);\n" > gen/gap-delivery.sql
for f in number xid delivery; do pgb "-f $(stage gen/gap-$f.sql) -c 1 -T 8" & done
pgb "-f $(stage gen/ob-e1.sql) -c 8 -j 2 -T 5"
wait
for f in number xid delivery; do pgb "-f $(stage gen/gap-$f.sql) -c 1 -t 200"; done
total=$(run "SELECT count(*) FROM m4.outbox_event")
for pair in "by-number:m4.seen" "by-transaction:m4.seen" "s1:m4.applied"; do
  s=${pair%%:*}; t=${pair##*:}
  echo "$s: $(run "SELECT count(DISTINCT event_id) FROM $t WHERE subscriber = '$s'") of $total events seen, $(run "SELECT $total - count(DISTINCT event_id) FROM $t WHERE subscriber = '$s'") never seen, $(run "SELECT count(*) - count(DISTINCT event_id) FROM $t WHERE subscriber = '$s'") seen twice"
done
