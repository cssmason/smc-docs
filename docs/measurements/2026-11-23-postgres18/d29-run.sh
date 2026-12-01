#!/usr/bin/env bash
# D29 (FEAT-0040): the rules of a firewall, read to check them one by one (run d16-run.sh first).
# Asked: an evaluation looks at every rule of a device. How long does reading them take for a device with 881, 5,000
# and 20,000 rules, (A) with the columns a check can ask about, (B) with the columns of one check that asks about no
# list, (D) with those of one check that asks about the services and where the traffic comes from, (C) as whole rows,
# the way an entity is loaded; what does each put on the wire; and what does the row policy add when the reader has
# 100 or every zone in scope instead of the zone of the device. Then the rules that count against a device for one
# control, kept one row for a rule so that each can have a finding of its own: fifty rules read whole by their
# identifiers; one page of the kept rows with their rules, the first page and one far down; how many there are;
# reading all of them to compare when the device is evaluated again; writing them the first time; and putting the
# result under another zone, which the rows under it follow.
# One client, 3 s per cell after 1 s that is not counted. Part 5 writes, inside transactions that are rolled back
# after a CHECKPOINT, and comes last.
set -euo pipefail
cd "$(dirname "$0")"; . ./lib.sh; mkdir -p gen
[ "${SKIP_SETUP:-0}" = 1 ] || psqlf d29-setup.sql >/dev/null 2>&1
part() { case " ${PARTS:-0 1 2 3 4 5} " in *" $1 "*) return 0 ;; *) return 1 ;; esac; }
one() { psqlm "-At -c \"$1\""; }
sql() { printf 'SET client_min_messages = warning;\n%s\n' "$1" > "$STAGE/run.sql"; chmod a+r "$STAGE/run.sql"; psqlm "-At -f $STAGE/run.sql" | grep -v -e '^SET$' || true; }
scope() { echo "BEGIN; SET LOCAL ROLE m16_module; SELECT set_config('app.zones', (SELECT list FROM m29.scope WHERE label = '$1' AND zones = $2), true) IS NOT NULL;"; }
mk() { printf '%s\n%s\nCOMMIT;\n' "$(scope "$1" "$2" | sed 's/; /;\n/g')" "$3" > gen/d29-cell.sql; }
cell() { bench gen/d29-cell.sql 1 "${SECS:-3}" | sed 's/.* tps, //; s/ ms//'; }
row() { # row <label> <device> <sql>: one cell for each scope
  local out="" n
  for n in 1 100 1000; do mk "$2" "$n" "$3"; SECS=1 cell >/dev/null; out="$out $(printf '%9s' "$(cell)")"; done
  printf '%-58s%s\n' "$1" "$out"
}
head3() { printf '%-58s %9s %9s %9s\n' "$1 (ms per transaction)" "own zone" "100" "1,000"; }
SET_OF() { echo "(SELECT rule_set_id FROM m29.pick WHERE label = '$1')"; }
A="id, rule_key, position, name, action, is_enabled, source_zones, destination_zones, is_source_any, source_addresses, is_destination_any,
  destination_addresses, is_any_service, services, unreadable_services, applications, is_source_negated, is_destination_negated,
  has_address_translation, is_logged, comment, hit_count, last_hit_at, read_issues"
B="id, rule_key, position, action, is_enabled, is_logged"
D="id, rule_key, position, action, is_enabled, is_source_any, source_addresses, is_source_negated, is_any_service, services, unreadable_services"
READ() { echo "SELECT $2 FROM m29.device_rule WHERE rule_set_id = $(SET_OF "$1") AND source_gone_at IS NULL ORDER BY position, rule_key;"; }

if part 0; then
echo "== 0. the rules"
echo "sets: $(one "SELECT count(*) FROM m29.device_rule_set"); rules: $(one "SELECT count(*) FROM m29.device_rule"), of which the source still gives $(one "SELECT count(*) FROM m29.device_rule WHERE source_gone_at IS NULL")"
echo "table $(one "SELECT pg_size_pretty(pg_table_size('m29.device_rule'))"), indexes $(one "SELECT pg_size_pretty(pg_indexes_size('m29.device_rule'))"); a row is $(one "SELECT round(avg(pg_column_size(r.*))) FROM m29.device_rule r") bytes, of which raw $(one "SELECT round(avg(pg_column_size(raw))) FROM m29.device_rule") and the addresses and services $(one "SELECT round(avg(pg_column_size(source_addresses) + pg_column_size(destination_addresses) + pg_column_size(services))) FROM m29.device_rule")"
echo "a rule names $(one "SELECT round(avg(jsonb_array_length(source_addresses) + jsonb_array_length(destination_addresses)), 1) FROM m29.device_rule") addresses and $(one "SELECT round(avg(jsonb_array_length(services)), 1) FROM m29.device_rule") services; with something unreadable: $(one "SELECT count(*) FROM m29.device_rule WHERE read_issues <> '[]'")"
echo "the three devices: $(one "SELECT string_agg(p.label || ' asked for, ' || (SELECT count(*) FROM m29.device_rule r WHERE r.rule_set_id = p.rule_set_id AND r.source_gone_at IS NULL) || ' still given', '; ' ORDER BY length(p.label), p.label) FROM m29.pick p")"
fi

if part 1; then
echo
echo "== 1. every rule of one device, by what is read and by how many zones the reader has in scope"
head3 "what is read"
for d in 881 5000 20000; do
  row "$d rules, A the columns a check can ask about" "$d" "$(READ "$d" "$A")"
  row "$d rules, B the columns of one check, no list" "$d" "$(READ "$d" "$B")"
  row "$d rules, D one check, services and source addresses" "$d" "$(READ "$d" "$D")"
  row "$d rules, C whole rows" "$d" "$(READ "$d" "*")"
done
fi

if part 2; then
echo
echo "== 2. where the time goes: the device with 20,000 rules, read once with the plan"
for shape in A B D C; do
  case $shape in A) cols=$A ;; B) cols=$B ;; D) cols=$D ;; *) cols="*" ;; esac
  for n in 1 1000; do
    out=$(sql "$(scope 20000 "$n") EXPLAIN (ANALYZE, SERIALIZE, BUFFERS, COSTS OFF, TIMING OFF) $(READ 20000 "$cols") ROLLBACK;" 2>&1)
    printf '%s, %5s zones in scope: %s; execution %s ms; on the wire %s; %s\n' "$shape" "$n" \
      "$(echo "$out" | grep -E 'Index Scan|Seq Scan|Bitmap Heap|Sort ' | sed 's/^ *//; s/^-> *//; s/ (actual.*//' | head -3 | paste -sd'|' | sed 's/|/ | /g')" \
      "$(echo "$out" | sed -n 's/^Execution Time: \([0-9.]*\) ms/\1/p')" \
      "$(echo "$out" | sed -n 's/^Serialization: .*output=\([0-9]*\)kB.*/\1 kB/p')" \
      "$(echo "$out" | grep -m1 'Rows Removed by Filter' | sed 's/^ *//' || true)"
  done
done
fi

if part 3; then
echo
echo "== 3. fifty rules read whole by their identifiers (one page of the rules that count against a device)"
head3 "what is read"
for d in 881 20000; do
  row "$d rules, the fifty of a page, A and the three labels" "$d" "SELECT $A, source_label, destination_label, service_label, first_seen_at, last_seen_at, source_gone_at, zone_id, rule_set_id FROM m29.device_rule WHERE id = ANY ((SELECT page FROM m29.pick WHERE label = '$d')::uuid[]) ORDER BY position, rule_key;"
done
fi

RESULT() { echo "(SELECT id FROM m29.result WHERE label = '$1')"; }
PAGE() { echo "SELECT c.rule_id, c.failed_checks, c.undetermined_checks, c.finding_id, c.exception_request_id, c.rate_effect, c.mute_rule_id, c.created_at, r.zone_id, r.rule_set_id,
  r.rule_key, r.position, r.name, r.action, r.is_enabled, r.source_zones, r.destination_zones, r.is_source_any, r.source_addresses, r.is_destination_any, r.destination_addresses,
  r.is_any_service, r.services, r.unreadable_services, r.applications, r.is_logged, r.comment, r.hit_count, r.last_hit_at, r.source_label, r.destination_label, r.service_label, r.read_issues
  FROM (SELECT * FROM m29.result_rule c WHERE c.result_id = $(RESULT "$1") $2 ORDER BY c.position, c.rule_key LIMIT 51) c
  JOIN m29.device_rule r ON r.id = c.rule_id ORDER BY c.position, c.rule_key;"; }

if part 4; then
echo
echo "== 4. the rules kept under a result, for the device with 20,000 rules"
echo "rows kept: $(one "SELECT string_agg(t.label || ' asked for, ' || (SELECT count(*) FROM m29.result_rule c WHERE c.result_id = t.id) || ' kept, of which ' || (SELECT count(*) FROM m29.result_rule c WHERE c.result_id = t.id AND c.finding_id IS NULL) || ' could not be told', '; ' ORDER BY length(t.label), t.label) FROM m29.result t WHERE t.label <> 'new'"); the table is $(one "SELECT pg_size_pretty(pg_table_size('m29.result_rule'))"), its indexes $(one "SELECT pg_size_pretty(pg_indexes_size('m29.result_rule'))")"
head3 "what is read"
for n in 200 18000; do
  row "$n kept, the first page with its rules" 20000 "$(PAGE "$n" "")"
done
row "18000 kept, a page far down with its rules" 20000 "$(PAGE 18000 "AND (c.position, c.rule_key) > (15000, '')")"
row "18000 kept, a page of those not told, the first" 20000 "$(PAGE 18000 "AND c.failed_checks = '{}'")"
row "18000 kept, how many, up to 10,001" 20000 "SELECT count(*) FROM (SELECT 1 FROM m29.result_rule c WHERE c.result_id = $(RESULT 18000) LIMIT 10001) x;"
for n in 200 2000 18000; do
  row "$n kept, all of them read to compare" 20000 "SELECT c.rule_id, c.failed_checks, c.undetermined_checks, c.finding_id FROM m29.result_rule c WHERE c.result_id = $(RESULT "$n");"
done
fi

if part 5; then
echo
echo "== 5. writing them (every zone in scope, rolled back)"
lsn() { echo "pg_current_wal_insert_lsn()"; }
write() { # write <label> <statement>
  sql "CHECKPOINT;" >/dev/null
  local out
  out=$(sql "$(scope 20000 1000)
CREATE TEMP TABLE w ON COMMIT DROP AS SELECT $(lsn) AS l0, clock_timestamp() AS t0;
$2
SELECT round(extract(epoch FROM clock_timestamp() - t0) * 1000) || ' ms  ' || pg_size_pretty(pg_wal_lsn_diff($(lsn), l0)) || ' WAL' FROM w;
ROLLBACK;" | tail -1)
  printf '%-74s %s\n' "$1" "$out"
}
for n in 200 2000 18000; do
  write "the first time, $n rules that count against the device" "INSERT INTO m29.result_rule (result_id, zone_id, rule_id, rule_key, rule_name, position, failed_checks, undetermined_checks, finding_id)
    SELECT $(RESULT new), r.zone_id, r.id, r.rule_key, r.name, r.position, '{0}', '{}', uuidv7() FROM m29.device_rule r
    WHERE r.rule_set_id = $(SET_OF 20000) AND r.source_gone_at IS NULL ORDER BY r.position LIMIT $n;"
done
FIRST200="SELECT id FROM m29.result_rule WHERE result_id = $(RESULT 18000) ORDER BY position, rule_key LIMIT 200"
write "200 of 18,000 stop counting and 200 others start" "DELETE FROM m29.result_rule c WHERE c.id IN ($FIRST200);
    INSERT INTO m29.result_rule (result_id, zone_id, rule_id, rule_key, rule_name, position, failed_checks, undetermined_checks, finding_id)
    SELECT $(RESULT 18000), r.zone_id, r.id, r.rule_key, r.name, r.position, '{0}', '{}', uuidv7() FROM m29.device_rule r
    WHERE r.rule_set_id = $(SET_OF 20000) AND r.source_gone_at IS NULL ORDER BY r.position DESC LIMIT 200;"
write "an exception takes effect for 200 of the 18,000" "UPDATE m29.result_rule c SET exception_request_id = '00000000-0000-7000-8000-00000000e001', rate_effect = 'none', updated_at = now()
    WHERE c.id IN ($FIRST200);"
write "the device goes under another zone, 18,000 rows follow the result" "SET LOCAL ROLE postgres; UPDATE m29.result SET zone_id = (SELECT id FROM m16.zone WHERE id <> m29.result.zone_id ORDER BY id LIMIT 1) WHERE label = '18000';"
sql "VACUUM (ANALYZE) m29.result_rule;" >/dev/null
fi
