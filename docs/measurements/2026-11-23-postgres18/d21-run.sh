#!/usr/bin/env bash
# D21 (FEAT-0033): the list of weaknesses with how many open findings each has in the scope of the caller, and the
# counts of findings by severity; on the data of D16 to D20 (run d20-run.sh first).
# Asked: where does the list start from (the findings of the zones in scope, a row kept for each zone and weakness,
# or the weaknesses in the order of the list), with the filters that are a number on the weakness (known to be
# exploited, the probability, the rating); can the counts by severity be counted each time or must they be kept; and
# what does keeping them cost when findings come in, go, or change level; what does it cost a scan that only says
# "seen again"; and what happens when two writers change counted things at once.
# Reads: one client, 3 seconds a cell, as the role of a module under the row policy. Writes: each line ran once.
# PARTS="1" runs only that part; SKIP_SETUP=1 keeps the tables of the last run.
set -euo pipefail
cd "$(dirname "$0")"; . ./lib.sh; mkdir -p gen
part() { case " ${PARTS:-0 1 2 3 4 5} " in *" $1 "*) return 0 ;; *) return 1 ;; esac; }
one() { psqlm "-At -c \"$1\""; }
sql() { # stops the script when the statement fails, so that no line is printed for work that was not done
  local out; printf 'SET client_min_messages = warning;\n%s\n' "$1" > "$STAGE/run.sql"; chmod a+r "$STAGE/run.sql"
  out=$(psqlm "-At -f $STAGE/run.sql") || { echo "a statement failed: see the error above" >&2; exit 1; }
  printf '%s\n' "$out" | grep -v -e '^SET$' -e '^DO$' -e '^COMMIT$' -e '^BEGIN$' -e '^$' || true
}
lsn() { one "SELECT pg_current_wal_lsn()"; }
timed() { # timed <label> <sql>: one run, wall time and WAL written
  local a b t0 t1; a=$(lsn); t0=$(date +%s.%N); sql "$2" >/dev/null; t1=$(date +%s.%N); b=$(lsn)
  printf '%-92s %8.0f ms %10s WAL\n' "$1" "$(echo "($t1 - $t0) * 1000" | bc -l)" "$(one "SELECT pg_size_pretty(pg_wal_lsn_diff('$b', '$a'))")"
}
mk() { # mk <zones in scope> <sql> [settings]: a transaction as a module with that scope
  { printf 'BEGIN;\nSET LOCAL ROLE m16_module;\n'
    printf "SELECT set_config('app.zones', (SELECT zones FROM m16.scope_set WHERE n = %s), true);\n" "$1"
    for s in ${3:-}; do case $s in *=*) printf 'SET LOCAL %s;\n' "${s/=/ = }" ;; *) printf 'SET LOCAL %s = off;\n' "$s" ;; esac; done
    printf '%s\nCOMMIT;\n' "$2"; } > gen/d21-cell.sql
}
cell() { bench gen/d21-cell.sql 1 "${SECS:-3}" | sed 's/.* tps, //; s/ ms//'; }
row() { local out="" n; for n in ${SCOPES:-0 1 20 100 1000}; do mk "$n" "$2" "${3:-}"; out="$out $(printf '%9s' "$(cell)")"; done; printf '%-78s%s\n' "$1" "$out"; }
head4() { printf '%-78s %9s %9s %9s %9s %9s\n' "$1 (ms per transaction)" "small" "1 zone" "20" "100" "1,000"; }
[ "${SKIP_SETUP:-0}" = 1 ] || psqlf d21-setup.sql >/dev/null

# The page: 50 weaknesses with a finding in scope, the highest score first. $1 filters the weaknesses (a join), $2 is
# the order (score or count).
W_JOIN() { case "${1:-}" in
  kev) echo "JOIN m16.weakness w ON w.id = s.weakness_id AND w.known_exploited" ;;
  epss) echo "JOIN m16.weakness w ON w.id = s.weakness_id AND w.epss_percentile >= 0.9" ;;
  cvss) echo "JOIN m16.weakness w ON w.id = s.weakness_id AND w.cvss_base >= 9.0" ;;
  *) echo "" ;; esac; }
ORDER() { [ "${1:-score}" = count ] && echo "ORDER BY g.c DESC, g.weakness_id" || echo "ORDER BY s.score DESC, g.weakness_id"; }
# (a) gather the open findings of the zones in scope by weakness, from the index alone
FROM_FINDINGS() { echo "SELECT g.weakness_id, s.score, g.c FROM (SELECT weakness_id, count(*) AS c FROM m16.finding_detail WHERE state = 'open' GROUP BY weakness_id) g
  JOIN m16.weakness_score s ON s.weakness_id = g.weakness_id $(W_JOIN "${1:-}") $(ORDER "${2:-}") LIMIT 50;"; }
# (c) the same from the row kept for each zone and weakness
FROM_PAIRS() { echo "SELECT g.weakness_id, s.score, g.c FROM (SELECT weakness_id, sum(open_count) AS c FROM m16.zone_weakness GROUP BY weakness_id) g
  JOIN m16.weakness_score s ON s.weakness_id = g.weakness_id $(W_JOIN "${1:-}") $(ORDER "${2:-}") LIMIT 50;"; }
# (b) walk the weaknesses in the order of the list and ask each how many findings it has in scope
BY_WEAKNESS() { # BY_WEAKNESS <filter> <pairs|findings>
  local ask="SELECT sum(p.open_count) AS c FROM m16.zone_weakness p WHERE p.weakness_id = s.weakness_id"
  [ "${2:-pairs}" = findings ] && ask="SELECT count(*) AS c FROM m16.finding_detail d WHERE d.weakness_id = s.weakness_id AND d.state = 'open'"
  echo "SELECT s.weakness_id, s.score, x.c FROM m16.weakness_score s $(W_JOIN "${1:-}") CROSS JOIN LATERAL ($ask) x
  WHERE x.c > 0 ORDER BY s.score DESC, s.weakness_id LIMIT 50;"; }
# (d) every zone is in scope: one row a weakness
TOTALS() { echo "SELECT s.weakness_id, s.score, g.c FROM (SELECT weakness_id, open_count AS c FROM m16.weakness_open WHERE open_count > 0) g
  JOIN m16.weakness_score s ON s.weakness_id = g.weakness_id $(W_JOIN "${1:-}") $(ORDER "${2:-}") LIMIT 50;"; }
TOTALS_VIEW() { TOTALS "$@" | sed 's/m16.weakness_open/m16.pub_weakness_open/'; }
IN_SCOPE="zone_id = ANY (string_to_array((SELECT zones FROM m16.scope_set WHERE n = \$n), ',')::uuid[])"

if part 0; then
echo "== 0. the data"
echo "open findings: $(one "SELECT count(*) FROM m16.finding_detail WHERE state = 'open'"); not at the severity of their weakness: $(one "SELECT count(*) FROM m16.finding_detail d JOIN m16.weakness_score s ON s.weakness_id = d.weakness_id WHERE d.state = 'open' AND d.severity_rank <> s.severity_rank"); by disposition: $(one "SELECT string_agg(disposition || ' ' || c, ', ' ORDER BY disposition) FROM (SELECT disposition, count(*) c FROM m16.finding_detail WHERE state = 'open' GROUP BY 1) t")"
echo "weaknesses: $(one "SELECT count(*) FROM m16.weakness"), with an open finding: $(one "SELECT count(*) FROM m16.weakness_open WHERE open_count > 0"); known to be exploited $(one "SELECT count(*) FROM m16.weakness WHERE known_exploited"), probability in the top tenth $(one "SELECT count(*) FROM m16.weakness WHERE epss_percentile >= 0.9"), rating 9.0 or more $(one "SELECT count(*) FROM m16.weakness WHERE cvss_base >= 9.0")"
echo "rows for a zone and a weakness: $(one "SELECT count(*) FROM m16.zone_weakness"), $(one "SELECT pg_size_pretty(pg_total_relation_size('m16.zone_weakness'))") with indexes; findings a row: mean $(one "SELECT round(avg(open_count), 2) FROM m16.zone_weakness"), most $(one "SELECT max(open_count) FROM m16.zone_weakness"); the table of findings is $(one "SELECT pg_size_pretty(pg_total_relation_size('m16.finding_detail'))"), its index by zone and weakness $(one "SELECT pg_size_pretty(pg_relation_size('m16.finding_zone_weakness'))")"
echo "rows of kept counts (zone, severity, disposition): $(one "SELECT count(*) FROM m16.zone_finding_count")"
for n in 0 1 20 100 1000; do
  echo "scope of $n zones (0 is the one zone with the fewest findings): $(one "SELECT count(*) || ' open findings of ' || count(DISTINCT weakness_id) || ' weaknesses' FROM m16.finding_detail WHERE state = 'open' AND zone_id = ANY (string_to_array((SELECT zones FROM m16.scope_set WHERE n = $n), ',')::uuid[])")"
done
fi

if part 1; then
echo "== 1. a page of the list of weaknesses: 50 with an open finding in scope"
head4 "the highest score first"
row "(a) from the findings of the zones in scope, index only" "$(FROM_FINDINGS)"
row "(a) the same, reading the rows themselves (no index of its own)" "$(FROM_FINDINGS)" "enable_indexonlyscan"
row "(c) from the rows kept for each zone and weakness" "$(FROM_PAIRS)"
row "(b) from the weaknesses in order, each asked through the kept rows" "$(BY_WEAKNESS "" pairs)"
row "(b) from the weaknesses in order, each asked through its findings" "$(BY_WEAKNESS "" findings)"
SCOPES="1000" row "(d) every zone in scope: from one row a weakness (last column only)" "$(TOTALS)" | sed 's/^\(.\{78\}\)\(.*\)$/\1                                        \2/'
row "(d) through a view that answers only when no finding lies outside the scope" "$(TOTALS_VIEW)"
echo "    rows that view gives each scope: $(for n in 0 1 20 100 1000; do printf '%s ' "$(one "BEGIN; SET LOCAL ROLE m16_module; SELECT set_config('app.zones', (SELECT zones FROM m16.scope_set WHERE n = $n), true) IS NULL; SELECT count(*) FROM m16.pub_weakness_open; COMMIT;" | tail -1)"; done)"
head4 "only weaknesses known to be exploited"
row "(a) from the findings" "$(FROM_FINDINGS kev)"
row "(c) from the kept rows" "$(FROM_PAIRS kev)"
row "(b) from the weaknesses, through the kept rows" "$(BY_WEAKNESS kev pairs)"
row "(b) from the weaknesses, through their findings" "$(BY_WEAKNESS kev findings)"
head4 "only weaknesses with a probability in the top tenth"
row "(a) from the findings" "$(FROM_FINDINGS epss)"
row "(c) from the kept rows" "$(FROM_PAIRS epss)"
row "(b) from the weaknesses, through the kept rows" "$(BY_WEAKNESS epss pairs)"
row "(b) from the weaknesses, through their findings" "$(BY_WEAKNESS epss findings)"
head4 "only weaknesses rated 9.0 or more"
row "(a) from the findings" "$(FROM_FINDINGS cvss)"
row "(c) from the kept rows" "$(FROM_PAIRS cvss)"
row "(b) from the weaknesses, through the kept rows" "$(BY_WEAKNESS cvss pairs)"
head4 "the weakness with the most findings in scope first"
row "(a) from the findings" "$(FROM_FINDINGS "" count)"
row "(c) from the kept rows" "$(FROM_PAIRS "" count)"
SCOPES="1000" row "(d) every zone in scope: from one row a weakness (last column only)" "$(TOTALS "" count)" | sed 's/^\(.\{78\}\)\(.*\)$/\1                                        \2/'
head4 "how many weaknesses there are in scope, counted up to 10,001"
row "(a) from the findings" "SELECT count(*) FROM (SELECT 1 FROM m16.finding_detail WHERE state = 'open' GROUP BY weakness_id LIMIT 10001) t;"
row "(c) from the kept rows" "SELECT count(*) FROM (SELECT 1 FROM m16.zone_weakness GROUP BY weakness_id LIMIT 10001) t;"
row "(b) each weakness asked whether it has one, through its findings" "SELECT count(*) FROM (SELECT 1 FROM m16.weakness_score s CROSS JOIN LATERAL (SELECT 1 FROM m16.finding_detail d WHERE d.weakness_id = s.weakness_id AND d.state = 'open' LIMIT 1) x LIMIT 10001) t;"
SCOPES="1000" row "(d) every zone in scope: from one row a weakness (last column only)" "SELECT count(*) FROM (SELECT 1 FROM m16.weakness_open WHERE open_count > 0 LIMIT 10001) t;" | sed 's/^\(.\{78\}\)\(.*\)$/\1                                        \2/'
row "(b) each weakness asked whether it has one, through the kept rows" "SELECT count(*) FROM (SELECT 1 FROM m16.weakness_score s CROSS JOIN LATERAL (SELECT 1 FROM m16.zone_weakness p WHERE p.weakness_id = s.weakness_id LIMIT 1) x LIMIT 10001) t;"
row "(d) through the view" "SELECT count(*) FROM (SELECT 1 FROM m16.pub_weakness_open WHERE open_count > 0 LIMIT 10001) t;"
head4 "how many of the 207 weaknesses known to be exploited have a finding in scope"
row "(a) from the findings" "SELECT count(*) FROM (SELECT weakness_id FROM m16.finding_detail WHERE state = 'open' GROUP BY weakness_id) g JOIN m16.weakness w ON w.id = g.weakness_id AND w.known_exploited;"
row "(b) each of the 207 asked whether it has one" "SELECT count(*) FROM m16.weakness w CROSS JOIN LATERAL (SELECT 1 FROM m16.finding_detail d WHERE d.weakness_id = w.id AND d.state = 'open' LIMIT 1) x WHERE w.known_exploited;"
head4 "how many of the 4,800 with a probability in the top tenth have one"
row "(a) from the findings" "SELECT count(*) FROM (SELECT weakness_id FROM m16.finding_detail WHERE state = 'open' GROUP BY weakness_id) g JOIN m16.weakness w ON w.id = g.weakness_id AND w.epss_percentile >= 0.9;"
row "(b) each of the 4,800 asked whether it has one" "SELECT count(*) FROM m16.weakness w CROSS JOIN LATERAL (SELECT 1 FROM m16.finding_detail d WHERE d.weakness_id = w.id AND d.state = 'open' LIMIT 1) x WHERE w.epss_percentile >= 0.9;"
fi

if part 2; then
echo "== 2. open findings by severity"
head4 "every disposition"
row "counted from the findings" "SELECT severity_rank, count(*) FROM m16.finding_detail WHERE state = 'open' GROUP BY 1;"
row "from the kept counts" "SELECT severity_rank, sum(open_count) FROM m16.zone_finding_count GROUP BY 1;"
head4 "under no exception and no mute rule"
row "counted from the findings" "SELECT severity_rank, count(*) FROM m16.finding_detail WHERE state = 'open' AND disposition = 'none' GROUP BY 1;"
row "from the kept counts" "SELECT severity_rank, sum(open_count) FROM m16.zone_finding_count WHERE disposition = 'none' GROUP BY 1;"
head4 "by zone, the 20 with the most critical and high findings"
row "counted from the findings" "SELECT zone_id, count(*) FROM m16.finding_detail WHERE state = 'open' AND severity_rank <= 2 GROUP BY 1 ORDER BY 2 DESC, 1 LIMIT 20;"
row "from the kept counts" "SELECT zone_id, sum(open_count) FROM m16.zone_finding_count WHERE severity_rank <= 2 GROUP BY 1 ORDER BY 2 DESC, 1 LIMIT 20;"
fi

if part 3; then
echo "== 3. keeping the numbers: 100,000 findings resolved and opened again (200 statements of 500), then one weakness changes level"
TURNS() { echo "DO \$\$ BEGIN FOR turn IN 0..199 LOOP UPDATE m16.finding_detail SET $1, updated_at = now(), version = version + 1 WHERE id = ANY ((SELECT ids FROM m16.finding_pick WHERE b = turn)::uuid[]); COMMIT; END LOOP; END \$\$;"; }
GONE="state = 'resolved', resolved_at = now()"; BACK="state = 'open', resolved_at = NULL"
triggers() { # triggers <ENABLE|DISABLE> <count|pair>
  sql "ALTER TABLE m16.finding_detail $1 TRIGGER $2_ins; ALTER TABLE m16.finding_detail $1 TRIGGER $2_upd;" >/dev/null
}
WRONG_COUNTS="SELECT count(*) FROM (SELECT zone_id, severity_rank, disposition, count(*)::int AS c FROM m16.finding_detail WHERE state = 'open' GROUP BY 1, 2, 3) a FULL JOIN (SELECT * FROM m16.zone_finding_count WHERE open_count <> 0) b USING (zone_id, severity_rank, disposition) WHERE a.c IS DISTINCT FROM b.open_count"
WRONG_PAIRS="SELECT count(*) FROM (SELECT zone_id, weakness_id, count(*)::int AS c FROM m16.finding_detail WHERE state = 'open' GROUP BY 1, 2) a FULL JOIN m16.zone_weakness b USING (zone_id, weakness_id) WHERE a.c IS DISTINCT FROM b.open_count"
WRONG_TOTALS="SELECT count(*) FROM (SELECT weakness_id, count(*)::int AS c FROM m16.finding_detail WHERE state = 'open' GROUP BY 1) a FULL JOIN (SELECT * FROM m16.weakness_open WHERE open_count <> 0) b USING (weakness_id) WHERE a.c IS DISTINCT FROM b.open_count"
both() { timed "  resolved, $1" "$(TURNS "$GONE")"; timed "  opened again, $1" "$(TURNS "$BACK")"; }
both "nothing kept"
triggers ENABLE count
both "the counts by zone, severity and disposition kept"
echo "     kept counts that differ from a fresh count: $(one "$WRONG_COUNTS")"
triggers ENABLE total
both "the counts and one row a weakness kept"
echo "     kept counts that differ: $(one "$WRONG_COUNTS"); rows for a weakness that differ: $(one "$WRONG_TOTALS")"
triggers DISABLE total
triggers ENABLE pair
both "the counts and the row for each zone and weakness kept"
echo "     kept counts that differ: $(one "$WRONG_COUNTS"); rows for a zone and weakness that differ: $(one "$WRONG_PAIRS")"
triggers DISABLE pair
BIG=$(one "SELECT weakness_id FROM m16.weakness_open ORDER BY open_count DESC, weakness_id LIMIT 1")
WAS=$(one "SELECT severity_rank FROM m16.weakness_score WHERE weakness_id = '$BIG'"); NOW=$([ "$WAS" = 1 ] && echo 2 || echo 1)
echo "the weakness with the most findings: $(one "SELECT open_count FROM m16.weakness_open WHERE weakness_id = '$BIG'") open, level $WAS"
LEVEL_TO() { echo "UPDATE m16.finding_detail SET severity_rank = $1, updated_at = now(), version = version + 1 WHERE weakness_id = '$BIG' AND state = 'open';"; }
timed "  its findings get another level in one statement, the counts kept" "$(LEVEL_TO "$NOW")"
timed "  and back, the counts kept" "$(LEVEL_TO "$WAS")"
triggers DISABLE count
timed "  another level, nothing kept" "$(LEVEL_TO "$NOW")"
timed "  and back, nothing kept" "$(LEVEL_TO "$WAS")"
echo "     kept counts that differ from a fresh count afterwards: $(one "$WRONG_COUNTS")"
sql "VACUUM (ANALYZE) m16.finding_detail; VACUUM (ANALYZE) m16.zone_weakness; VACUUM (ANALYZE) m16.zone_finding_count;" >/dev/null
fi

if part 4; then
echo "== 4. the list of findings, the most severe first, with and without the findings under an exception or a mute rule"
Z1=$(one "SELECT zones FROM m16.scope_set WHERE n = 1")
PAGE() { echo "SELECT id FROM m16.finding_detail WHERE $1 state = 'open' $2 ORDER BY severity_rank, first_seen_at, id LIMIT 51;"; }
printf '%-78s %9s %9s\n' "(ms per transaction)" "all" "none only"
SCOPES=1 row "one zone, read by its own index" "$(PAGE "zone_id = '$Z1' AND" "")" | tr -d '\n'; SCOPES=1 row "" "$(PAGE "zone_id = '$Z1' AND" "AND disposition = 'none'")" | sed 's/^ *//; s/^/ /'
SCOPES=1000 row "every zone, walking the order" "$(PAGE "" "")" "enable_bitmapscan enable_sort enable_seqscan" | tr -d '\n'; SCOPES=1000 row "" "$(PAGE "" "AND disposition = 'none'")" "enable_bitmapscan enable_sort enable_seqscan" | sed 's/^ *//; s/^/ /'
fi

if part 5; then
echo "== 5. the writes that change nothing counted, and two writers at once"
TURNS() { echo "DO \$\$ BEGIN FOR turn IN 0..199 LOOP UPDATE m16.finding_detail SET $1 WHERE id = ANY ((SELECT ids FROM m16.finding_pick WHERE b = turn)::uuid[]); COMMIT; END LOOP; END \$\$;"; }
CHANGED="updated_at = now(), version = version + 1"
GONE="state = 'resolved', resolved_at = now(), $CHANGED"; BACK="state = 'open', resolved_at = NULL, $CHANGED"
triggers() { sql "ALTER TABLE m16.finding_detail $1 TRIGGER $2_ins; ALTER TABLE m16.finding_detail $1 TRIGGER $2_upd;" >/dev/null; }
WRONG_COUNTS="SELECT count(*) FROM (SELECT zone_id, severity_rank, disposition, count(*)::int AS c FROM m16.finding_detail WHERE state = 'open' GROUP BY 1, 2, 3) a FULL JOIN (SELECT * FROM m16.zone_finding_count WHERE open_count <> 0) b USING (zone_id, severity_rank, disposition) WHERE a.c IS DISTINCT FROM b.open_count"
WRONG_TOTALS="SELECT count(*) FROM (SELECT weakness_id, count(*)::int AS c FROM m16.finding_detail WHERE state = 'open' GROUP BY 1) a FULL JOIN (SELECT * FROM m16.weakness_open WHERE open_count <> 0) b USING (weakness_id) WHERE a.c IS DISTINCT FROM b.open_count"
OPEN_NOW="SELECT count(*) FROM m16.finding_detail WHERE state = 'open'"
echo "100,000 findings seen again (200 statements of 500; only the time last seen changes); a checkpoint before each line:"
sql "$(TURNS "last_seen_at = now()")" >/dev/null   # not timed: brings the rows into memory
seen() { sql "CHECKPOINT;" >/dev/null; timed "  $1" "$(TURNS "last_seen_at = now()")"; }
seen "nothing kept"
triggers ENABLE count; triggers ENABLE total
seen "two functions, each adds the statement up and finds nothing to write"
triggers DISABLE count; triggers DISABLE total; triggers ENABLE sync
seen "one function that first looks whether anything counted changed"
triggers DISABLE sync
seen "nothing kept, once more"
triggers ENABLE sync
echo "the same 100,000 resolved and opened again, kept by the one function:"
sql "CHECKPOINT;" >/dev/null; timed "  resolved" "$(TURNS "$GONE")"; sql "CHECKPOINT;" >/dev/null; timed "  opened again" "$(TURNS "$BACK")"
echo "     kept counts that differ from a fresh count: $(one "$WRONG_COUNTS"); rows for a weakness that differ: $(one "$WRONG_TOTALS")"
A=$(one "SELECT asset_id FROM m16.finding_detail WHERE state = 'open' GROUP BY 1 ORDER BY count(*) DESC, 1 LIMIT 1")
ZA=$(one "SELECT zone_id FROM m16.asset WHERE id = '$A'"); ZB=$(one "SELECT id FROM m16.zone WHERE id <> '$ZA' ORDER BY n LIMIT 1")
echo "the asset with the most open findings ($(one "SELECT count(*) FROM m16.finding_detail WHERE asset_id = '$A' AND state = 'open'")) moves to another zone and back; its findings follow by the foreign key:"
timed "  moved" "UPDATE m16.asset SET zone_id = '$ZB' WHERE id = '$A';"
echo "     kept counts that differ from a fresh count: $(one "$WRONG_COUNTS")"
timed "  and back" "UPDATE m16.asset SET zone_id = '$ZA' WHERE id = '$A';"
echo "     kept counts that differ from a fresh count: $(one "$WRONG_COUNTS")"

# Two sessions, each with half of the 200 statements: first all its findings resolved, then all opened again.
# $1 statements make one transaction; $2 is whether the function queues the writers on one lock.
two() {
  local per=$1 queue=$2 k b n t0 t1 dead
  for k in 0 1; do
    { printf 'SET client_min_messages = warning;\nSET m16.queue = %s;\n' "$queue"
      for set in "$GONE" "$BACK"; do n=0
        for b in $(seq $k 2 199); do
          [ $((n % per)) = 0 ] && printf 'BEGIN;\n'
          printf "UPDATE m16.finding_detail SET %s WHERE id = ANY ((SELECT ids FROM m16.finding_pick WHERE b = %s)::uuid[]);\n" "$set" "$b"
          n=$((n + 1)); [ $((n % per)) = 0 ] && printf 'COMMIT;\n'
        done
        [ $((n % per)) = 0 ] || printf 'COMMIT;\n'
      done; } > "$STAGE/d21-writer$k.sql"; chmod a+r "$STAGE/d21-writer$k.sql"
  done
  sql "CHECKPOINT;" >/dev/null; t0=$(date +%s.%N)
  for k in 0 1; do as_pg "$PGBIN/psql -X -q -p $PGPORT -U $PGSUPER -d $MDB -f $STAGE/d21-writer$k.sql" > /dev/null 2> "$STAGE/d21-writer$k.err" & done
  wait; t1=$(date +%s.%N)
  dead=$(cat "$STAGE/d21-writer0.err" "$STAGE/d21-writer1.err" | grep -c 'deadlock detected' || true)
  # a transaction a deadlock ended left its findings as they were: open them all again, then compare
  sql "$(TURNS "$BACK")" >/dev/null
  printf '  %-58s %6.1f s; deadlocks %3s; kept numbers that differ %s and %s; open findings %s\n' "$3" "$(echo "$t1 - $t0" | bc -l)" "$dead" "$(one "$WRONG_COUNTS")" "$(one "$WRONG_TOTALS")" "$(one "$OPEN_NOW")"
}
echo "two writers at once, 50,000 findings each, resolved and opened again (one writer alone: the two lines above):"
two 1 off "one statement a transaction, no lock"
two 5 off "five statements a transaction, no lock"
two 5 on "five statements a transaction, one lock for the kept numbers"
two 1 on "one statement a transaction, one lock"
triggers DISABLE sync
sql "VACUUM (ANALYZE) m16.finding_detail; VACUUM (ANALYZE) m16.zone_finding_count; VACUUM (ANALYZE) m16.weakness_open;" >/dev/null
fi
