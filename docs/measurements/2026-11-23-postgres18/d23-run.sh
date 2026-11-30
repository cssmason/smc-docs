#!/usr/bin/env bash
# D23 (FEAT-0034): the daily look that ends open findings no scan has confirmed for 90 days, on the findings of D21
# with the counts D21 keeps (run d21-run.sh first).
# Asked: what does it cost to leave alone the findings a stale source still reports (one more look into the links
# of each old finding); and when many findings are to be ended 10,000 a transaction, does each batch look through
# the table again for its 10,000, or does one look write the list down first.
# Reads: one client, 3 seconds a cell, as the role of a module whose scope is every zone. Writes: each line ran once.
# Everything is put back at the end; SKIP_SETUP=1 keeps the tables of the last run.
set -euo pipefail
cd "$(dirname "$0")"; . ./lib.sh; mkdir -p gen
one() { psqlm "-At -c \"$1\""; }
sql() { # stops the script when the statement fails, so that no line is printed for work that was not done
  local out; printf 'SET client_min_messages = warning;\n%s\n' "$1" > "$STAGE/run.sql"; chmod a+r "$STAGE/run.sql"
  out=$(psqlm "-At -f $STAGE/run.sql") || { echo "a statement failed: see the error above" >&2; exit 1; }
  printf '%s\n' "$out" | grep -v -e '^SET$' -e '^DO$' -e '^COMMIT$' -e '^BEGIN$' -e '^$' || true
}
lsn() { one "SELECT pg_current_wal_lsn()"; }
timed() { # timed <label> <sql>: one run, wall time and WAL written
  local a b t0 t1; sql "CHECKPOINT;" >/dev/null; a=$(lsn); t0=$(date +%s.%N); sql "$2" >/dev/null; t1=$(date +%s.%N); b=$(lsn)
  printf '%-92s %8.0f ms %10s WAL\n' "$1" "$(echo "($t1 - $t0) * 1000" | bc -l)" "$(one "SELECT pg_size_pretty(pg_wal_lsn_diff('$b', '$a'))")"
}
look() { # look <label> <sql>: read as a module whose scope is every zone
  { printf 'BEGIN;\nSET LOCAL ROLE m16_module;\n'
    printf "SELECT set_config('app.zones', (SELECT zones FROM m16.scope_set WHERE n = 1000), true);\n"
    printf '%s\nCOMMIT;\n' "$2"; } > gen/d23-cell.sql
  printf '%-92s %8s ms\n' "$1" "$(bench gen/d23-cell.sql 1 "${SECS:-3}" | sed 's/.* tps, //; s/ ms//')"
}
[ "${SKIP_SETUP:-0}" = 1 ] || psqlf d23-setup.sql >/dev/null

OLD="state = 'open' AND last_seen_at < now() - interval '90 days'"
STALE_LINK="SELECT 1 FROM m16.finding_link l JOIN m16.scan_source x ON x.id = l.source_id WHERE l.finding_id = d.id AND l.is_reporting AND x.is_stale"
BY_TIME="SELECT count(*) FROM m16.finding_detail d WHERE $OLD;"
BY_SOURCE="SELECT count(*) FILTER (WHERE NOT stale) AS found, count(*) FILTER (WHERE stale) AS skipped FROM (SELECT EXISTS ($STALE_LINK) AS stale FROM m16.finding_detail d WHERE $OLD) t;"
WRONG_COUNTS="SELECT count(*) FROM (SELECT zone_id, severity_rank, disposition, count(*)::int AS c FROM m16.finding_detail WHERE state = 'open' GROUP BY 1, 2, 3) a FULL JOIN (SELECT * FROM m16.zone_finding_count WHERE open_count <> 0) b USING (zone_id, severity_rank, disposition) WHERE a.c IS DISTINCT FROM b.open_count"
WRONG_TOTALS="SELECT count(*) FROM (SELECT weakness_id, count(*)::int AS c FROM m16.finding_detail WHERE state = 'open' GROUP BY 1) a FULL JOIN (SELECT * FROM m16.weakness_open WHERE open_count <> 0) b USING (weakness_id) WHERE a.c IS DISTINCT FROM b.open_count"
size() { one "SELECT pg_size_pretty(pg_table_size('m16.finding_detail')) || ' and ' || pg_size_pretty(pg_indexes_size('m16.finding_detail')) || ' of indexes'"; }

echo "== 0. the data"
echo "open findings $(one "SELECT count(*) FROM m16.finding_detail WHERE state = 'open'"); links to the sources that report them $(one "SELECT count(*) FROM m16.finding_link") ($(one "SELECT pg_size_pretty(pg_total_relation_size('m16.finding_link'))")); sources $(one "SELECT count(*) FROM m16.scan_source"), stale $(one "SELECT count(*) FROM m16.scan_source WHERE is_stale")"
echo "the table of findings before: $(size)"

echo "== 1. the look, when no finding is old"
look "by the time alone" "$BY_TIME"
look "and leaving alone the findings a stale source still reports" "$BY_SOURCE"

echo "== 2. one open finding in twenty is 100 days old"
timed "making them old (not part of the look)" "UPDATE m16.finding_detail d SET last_seen_at = now() - interval '100 days' FROM m16.old_was w WHERE d.id = w.id;"
sql "VACUUM (ANALYZE) m16.finding_detail;" >/dev/null
echo "     old ones $(one "$BY_TIME"); found and skipped $(one "$BY_SOURCE")"
look "by the time alone" "$BY_TIME"
look "and leaving alone the findings a stale source still reports" "$BY_SOURCE"
sql "UPDATE m16.scan_source SET is_stale = false;" >/dev/null
look "the same when no source is stale" "$BY_SOURCE"
sql "UPDATE m16.scan_source SET is_stale = (n = 0);" >/dev/null

echo "== 3. ending them 10,000 a transaction, with the counts of D21 kept"
sql "ALTER TABLE m16.finding_detail ENABLE TRIGGER sync_ins; ALTER TABLE m16.finding_detail ENABLE TRIGGER sync_upd;" >/dev/null
END_SET="SET state = 'resolved', resolution = 'not-confirmed', resolved_at = now()"
BACK="UPDATE m16.finding_detail d SET state = 'open', resolution = NULL, resolved_at = NULL FROM m16.old_was w WHERE d.id = w.id AND d.state <> 'open';"
batches() { one "SELECT count(*) || ' batches, ' || sum(ended) || ' ended; a batch took ' || round(min(ms)) || ' to ' || round(max(ms)) || ' ms, the first ' || round((array_agg(ms ORDER BY n))[1]) || ' and the last full one ' || round((array_agg(ms ORDER BY n) FILTER (WHERE ended = 10000))[(count(*) FILTER (WHERE ended = 10000))::int]) FROM m16.batch_time WHERE way = '$1'"; }

echo "(a) each batch looks through the table again for its 10,000"
timed "  all of them" "DO \$\$ DECLARE t0 timestamptz; n int := 0; c int;
BEGIN
  LOOP
    t0 := clock_timestamp();
    UPDATE m16.finding_detail u $END_SET
    WHERE u.id IN (SELECT d.id FROM m16.finding_detail d WHERE d.$OLD AND NOT EXISTS ($STALE_LINK) LIMIT 10000);
    GET DIAGNOSTICS c = ROW_COUNT;
    EXIT WHEN c = 0;
    n := n + 1;
    INSERT INTO m16.batch_time VALUES ('again', n, extract(epoch FROM clock_timestamp() - t0) * 1000, c);
    COMMIT;
  END LOOP;
END \$\$;"
echo "     $(batches again)"
echo "     kept counts that differ from a fresh count: $(one "$WRONG_COUNTS") and $(one "$WRONG_TOTALS"); ended as not confirmed $(one "SELECT count(*) FROM m16.finding_detail WHERE resolution = 'not-confirmed'")"
timed "  opening them again (not part of the look)" "$BACK"
sql "VACUUM (ANALYZE) m16.finding_detail;" >/dev/null

echo "(b) one look writes the list down, each batch takes its 10,000 from the list"
timed "  the list" "INSERT INTO m16.lapse_candidate SELECT 1, d.id FROM m16.finding_detail d WHERE d.$OLD AND NOT EXISTS ($STALE_LINK);"
timed "  all of them" "DO \$\$ DECLARE last uuid := '00000000-0000-0000-0000-000000000000'; ids uuid[]; t0 timestamptz; n int := 0; c int;
BEGIN
  LOOP
    t0 := clock_timestamp();
    SELECT array_agg(finding_id ORDER BY finding_id) INTO ids
    FROM (SELECT finding_id FROM m16.lapse_candidate WHERE run_id = 1 AND finding_id > last ORDER BY finding_id LIMIT 10000) q;
    EXIT WHEN ids IS NULL;
    UPDATE m16.finding_detail d $END_SET WHERE d.id = ANY (ids) AND d.$OLD;
    GET DIAGNOSTICS c = ROW_COUNT;
    last := ids[array_upper(ids, 1)]; n := n + 1;
    INSERT INTO m16.batch_time VALUES ('list', n, extract(epoch FROM clock_timestamp() - t0) * 1000, c);
    COMMIT;
  END LOOP;
END \$\$;"
echo "     $(batches list)"
echo "     kept counts that differ from a fresh count: $(one "$WRONG_COUNTS") and $(one "$WRONG_TOTALS"); ended as not confirmed $(one "SELECT count(*) FROM m16.finding_detail WHERE resolution = 'not-confirmed'")"

echo "== 4. everything goes back"
timed "opening them again" "$BACK"
sql "ALTER TABLE m16.finding_detail DISABLE TRIGGER sync_ins; ALTER TABLE m16.finding_detail DISABLE TRIGGER sync_upd;" >/dev/null
sql "UPDATE m16.finding_detail d SET last_seen_at = w.last_seen_at FROM m16.old_was w WHERE d.id = w.id;" >/dev/null
echo "kept counts that differ from a fresh count: $(one "$WRONG_COUNTS") and $(one "$WRONG_TOTALS"); open findings $(one "SELECT count(*) FROM m16.finding_detail WHERE state = 'open'"); ended as not confirmed $(one "SELECT count(*) FROM m16.finding_detail WHERE resolution = 'not-confirmed'"); old ones $(one "$BY_TIME")"
sql "DROP TABLE m16.old_was, m16.scan_source, m16.finding_link, m16.lapse_candidate, m16.batch_time; VACUUM (ANALYZE) m16.finding_detail;" >/dev/null
echo "the table of findings afterwards: $(size)"
