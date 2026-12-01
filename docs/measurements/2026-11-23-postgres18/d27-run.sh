#!/usr/bin/env bash
# D27 (FEAT-0038): network segments from a CSV (run d6-run.sh and d2-more.sh first).
# Asked: with 20,000 segments in place, (1) how long does it take to say what each of 5,000 rows would do (add, put
# under another zone, change the note, remove, nothing), with the digest of that answer and the count of addresses
# that lie in the segments it changes; (2) how long does applying it take in one transaction, with a record in the
# audit trail for every change and a row for the background for every segment whose addresses must be looked at
# again, and how much does it write; (3) how long does one page of the list of all segments take; (4) what do the
# read records of one such page cost, one record for each zone on the page (FEAT-0003), by the order of the list.
# Reads: one client, 3 seconds a cell. The import is applied once, inside a transaction that is rolled back. The read
# records (D3's table of a record with the identifiers in an array, run d3-run.sh first) are written for 5 seconds a
# cell, committed, and taken out again.
set -euo pipefail
cd "$(dirname "$0")"; . ./lib.sh; mkdir -p gen
part() { case " ${PARTS:-0 1 2 3 4} " in *" $1 "*) return 0 ;; *) return 1 ;; esac; }
one() { psqlm "-At -c \"$1\""; }
cellf() { printf '%s;\n' "$1" > gen/d27-cell.sql; bench gen/d27-cell.sql 1 "${SECS:-3}" | sed 's/.* tps, //; s/ ms//'; }
line() { printf '%-96s %10s ms\n' "$1" "$(cellf "$2")"; }
[ "${SKIP_SETUP:-0}" = 1 ] || psqlf d27-setup.sql >/dev/null

# what each row would do
CLASSIFY="SELECT r.idx, r.action, r.zone_id, r.address_space_id, r.cidr, r.note, s.id AS segment_id, s.zone_id AS cur_zone, s.version AS cur_version,
       CASE WHEN z.id IS NULL THEN 'rejected'
            WHEN count(*) OVER (PARTITION BY r.address_space_id, r.cidr) > 1 THEN 'rejected'
            WHEN r.action = 'remove' THEN CASE WHEN s.id IS NULL THEN 'unchanged' WHEN s.zone_id <> r.zone_id THEN 'rejected' ELSE 'remove' END
            WHEN s.id IS NULL THEN 'add'
            WHEN s.zone_id <> r.zone_id THEN 'move'
            WHEN s.note IS DISTINCT FROM r.note THEN 'change-note'
            ELSE 'unchanged' END AS outcome
  FROM m6.import_row r LEFT JOIN m6.zone z ON z.id = r.zone_id
  LEFT JOIN m6.zone_segment s ON s.address_space_id = r.address_space_id AND s.cidr = r.cidr"
COUNTS="SELECT string_agg(outcome || ' ' || c, ', ' ORDER BY outcome) FROM (SELECT outcome, count(*) c FROM ($CLASSIFY) q GROUP BY 1) t"
DIGEST="SELECT encode(sha256(convert_to(string_agg(idx || ':' || outcome || ':' || coalesce(segment_id::text, '') || '.' || coalesce(cur_version::text, '') || ':' || zone_id || ':' || md5(coalesce(note, '')), ',' ORDER BY idx), 'UTF8')), 'hex') FROM ($CLASSIFY) q"
# the addresses that lie in a segment that would be added, put under another zone or removed
INSIDE() { echo "SELECT count(*) FROM (SELECT 1 FROM ($CLASSIFY) q JOIN m6.address_rls a
        ON a.address >= set_masklen(network(q.cidr)::inet, 128) AND a.address <= set_masklen(broadcast(q.cidr), 128)
        WHERE q.outcome IN ('add', 'move', 'remove') $1) x"; }

if part 0; then
echo "== 0. the segments and the file"
echo "segments: $(one "SELECT count(*) FROM m6.zone_segment") in $(one "SELECT count(DISTINCT zone_id) FROM m6.zone_segment") zones; addresses: $(one "SELECT count(*) FROM m6.address_rls"); rows of the file: $(one "SELECT count(*) FROM m6.import_row")"
echo "what the rows would do: $(one "$COUNTS")"
echo "addresses in the segments that would change: $(one "$(INSIDE "")")"
fi

if part 1; then
echo "== 1. before: what each row would do"
line "the outcome of each of the 5,000 rows, and how many of each" "$COUNTS"
line "the digest of the outcomes" "$DIGEST"
line "addresses in the segments that would change, counted up to 10,001" "$(INSIDE "LIMIT 10001")"
line "the same, counted to the end" "$(INSIDE "")"
fi

if part 2; then
echo "== 2. applying it: one transaction, rolled back"
{ printf 'SET client_min_messages = warning;\n'
  printf 'SELECT count(note) FROM m6.zone_segment \\gset warm_\nCHECKPOINT;\nBEGIN;\n'
  printf 'CREATE TEMP TABLE todo ON COMMIT DROP AS %s;\n' "$CLASSIFY"
  step() { printf "SELECT clock_timestamp() AS t0, pg_current_wal_insert_lsn() AS l0 \\\\gset\n%s\nSELECT rpad('%s', 96) || lpad(round(extract(epoch FROM clock_timestamp() - :'t0'::timestamptz) * 1000)::text, 8) || ' ms' || lpad(pg_size_pretty(pg_wal_lsn_diff(pg_current_wal_insert_lsn(), :'l0'::pg_lsn)), 11) || ' WAL';\n" "$2" "$1"; }
  step "  the segments: added, put under another zone, the note changed, removed" "
    INSERT INTO m6.zone_segment (zone_id, address_space_id, cidr, note) SELECT zone_id, address_space_id, cidr, note FROM todo WHERE outcome = 'add';
    UPDATE m6.zone_segment s SET zone_id = t.zone_id, note = t.note, version = s.version + 1 FROM todo t WHERE t.outcome = 'move' AND s.id = t.segment_id;
    UPDATE m6.zone_segment s SET note = t.note, version = s.version + 1 FROM todo t WHERE t.outcome = 'change-note' AND s.id = t.segment_id;
    DELETE FROM m6.zone_segment s USING todo t WHERE t.outcome = 'remove' AND s.id = t.segment_id;"
  step "  a row for the background for each segment added, put under another zone or removed" "
    INSERT INTO m6.segment_recalc (segment_id, cidr) SELECT segment_id, cidr FROM todo WHERE outcome IN ('add', 'move', 'remove');"
  step "  the audit trail: a record for each change, two for a segment moved, one for the import" "
    SELECT count(m2.audit_write_d('admin', 'applyZoneSegmentImport', jsonb_build_object('targetKind', 'zone-segment', 'zoneId', x.zone_id, 'outcome', x.outcome, 'cidr', x.cidr, 'note', x.note))) AS written
    FROM (SELECT zone_id, outcome, cidr, note, idx FROM todo WHERE outcome NOT IN ('unchanged', 'rejected')
          UNION ALL SELECT cur_zone, 'moved-out', cidr, note, idx FROM todo WHERE outcome = 'move' ORDER BY idx) x \\gset
    SELECT m2.audit_write_d('admin', 'applyZoneSegmentImport', jsonb_build_object('targetKind', 'zone-segment-import', 'rows', 5000)) \\gset one_"
  printf "SELECT '     segments now: ' || (SELECT count(*) FROM m6.zone_segment) || '; rows for the background: ' || (SELECT count(*) FROM m6.segment_recalc) || '; audit records written: ' || (:written + 1);\n"
  printf 'ROLLBACK;\n'; } > "$STAGE/d27-apply.sql"; chmod a+r "$STAGE/d27-apply.sql"
psqlm "-At -f $STAGE/d27-apply.sql" | grep -v -e '^SET$' -e '^BEGIN$' -e '^ROLLBACK$' -e '^CHECKPOINT$' -e '^SELECT ' -e '^INSERT ' -e '^UPDATE ' -e '^DELETE ' -e '^$' || true
echo "after the rollback: segments $(one "SELECT count(*) FROM m6.zone_segment"), rows for the background $(one "SELECT count(*) FROM m6.segment_recalc")"
psqlm "-At -c \"VACUUM m6.zone_segment\" -c \"VACUUM m6.segment_recalc\"" >/dev/null
fi

if part 3; then
echo "== 3. the list of all segments, 201 a page, by address space and network"
SCOPE() { echo "(SELECT array_agg(id) FROM m6.zone WHERE n < $1)"; }
PAGE1() { echo "SELECT id, zone_id, address_space_id, cidr, note FROM m6.zone_segment WHERE zone_id = ANY ($(SCOPE "$1")::uuid[]) ORDER BY address_space_id, cidr, id LIMIT 201"; }
LATER() { echo "SELECT id, zone_id, address_space_id, cidr, note FROM m6.zone_segment WHERE zone_id = ANY ($(SCOPE "$1")::uuid[]) AND (address_space_id, cidr, id) > ('00000000-0000-7000-8000-000000000001', '2001:db8:ff::8000/120', '00000000-0000-0000-0000-000000000000') ORDER BY address_space_id, cidr, id LIMIT 201"; }
COUNT() { echo "SELECT count(*) FROM m6.zone_segment WHERE zone_id = ANY ($(SCOPE "$1")::uuid[])"; }
printf '%-70s %9s %9s %9s %9s\n' "(ms per transaction)" "1 zone" "20" "100" "1,000"
for what in PAGE1 LATER COUNT; do
  out=""; for n in 1 20 100 1000; do out="$out $(printf '%9s' "$(cellf "$($what "$n")")")"; done
  case $what in PAGE1) label="the first page";; LATER) label="a later page";; COUNT) label="how many there are";; esac
  printf '%-70s%s\n' "$label" "$out"
done
fi

if part 4; then
echo "== 4. the read records of one page of 200 segments: one record for each zone on the page"
ZPP() { echo "SELECT min(c) || ' / ' || round(avg(c)) || ' / ' || max(c) FROM (SELECT count(DISTINCT zone_id) c FROM (SELECT zone_id, (row_number() OVER (ORDER BY $1) - 1) / 200 AS pg FROM m6.zone_segment) p GROUP BY pg) t"; }
echo "zones on a page, least / average / most, the list by address space and network: $(one "$(ZPP "address_space_id, cidr, id")")"
echo "zones on a page, least / average / most, the list by zone first: $(one "$(ZPP "zone_id, address_space_id, cidr, id")")"
one "SET client_min_messages = warning; DROP TABLE IF EXISTS m6.page_sample; CREATE TABLE m6.page_sample AS SELECT id, zone_id, (row_number() OVER (ORDER BY address_space_id, cidr, id) - 1)::int AS k FROM (SELECT id, zone_id, address_space_id, cidr FROM m6.zone_segment ORDER BY address_space_id, cidr, id LIMIT 200) p" >/dev/null
clean() { one "DELETE FROM m3.read_array WHERE operation = 'listAllZoneSegments'" >/dev/null; one "VACUUM m3.read_array" >/dev/null; }
recs() { # recs <label> <records the 200 identifiers of the page are split into>
  local l0 l1 out ms n
  printf "INSERT INTO m3.read_array (actor, operation, target_kind, zone_id, target_ids) SELECT 'user-1', 'listAllZoneSegments', 'zone-segment', (array_agg(zone_id))[1], array_agg(id) FROM m6.page_sample GROUP BY k %% %s;\n" "$2" > gen/d27-cell.sql
  cp gen/d27-cell.sql "$STAGE/"; chmod a+r "$STAGE/d27-cell.sql"
  clean
  l0=$(one "SELECT pg_current_wal_insert_lsn()")
  out=$(as_pg "$PGBIN/pgbench -n -p $PGPORT -U $PGSUPER -f $STAGE/d27-cell.sql -c 1 -j 1 -T ${RSECS:-5} $MDB" 2>&1)
  l1=$(one "SELECT pg_current_wal_insert_lsn()")
  ms=$(awk '/latency average/{print $4}' <<<"$out"); n=$(awk '/number of transactions actually processed/{print $NF}' <<<"$out")
  printf '%-54s %8s ms %8s bytes of WAL %8s bytes in the rows %7s pages written\n' "$1" "$ms" "$(one "SELECT round(pg_wal_lsn_diff('$l1', '$l0') / $n)")" \
    "$(one "SELECT round(sum(pg_column_size(r.*))::numeric / $n) FROM m3.read_array r WHERE operation = 'listAllZoneSegments'")" "$n"
  clean
}
echo "writing the read records of one page, committed, one client, ${RSECS:-5} seconds a cell:"
recs "  1 record of 200 identifiers (one zone on the page)" 1
recs "  10 records of 20 identifiers" 10
recs "  200 records of 1 identifier" 200
one "DROP TABLE m6.page_sample" >/dev/null
echo "read records left in the table: $(one "SELECT count(*) FROM m3.read_array WHERE operation = 'listAllZoneSegments'")"
fi
