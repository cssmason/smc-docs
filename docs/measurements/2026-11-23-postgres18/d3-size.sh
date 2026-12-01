#!/usr/bin/env bash
# D3, second part (AUDIT-Q04, AUDIT-Q05): what the three ways of recording a read cost in space, and how long
# "who saw this object" takes. PAGES list pages of 50 objects each are loaded with the indexes in place, the way
# they would accumulate; sizes are reported as loaded and again after REINDEX (the smallest the index can be).
# Run after d3-setup.sql (d3-run.sh does that). PAGES defaults to 200,000 = 10,000,000 object reads.
set -euo pipefail
cd "$(dirname "$0")"; . ./lib.sh; mkdir -p gen
PAGES=${PAGES:-200000}
run() { printf '%s\n' "$1" > "$STAGE/run.sql"; chmod a+r "$STAGE/run.sql"; psqlm "-At -f $STAGE/run.sql"; }
sizes() {
  run "SELECT 'R1 table ' || pg_size_pretty(pg_table_size('m3.read_array')) || ', GIN index ' || pg_size_pretty(pg_relation_size('m3.read_array_targets')) || ', total ' || pg_size_pretty(pg_total_relation_size('m3.read_array')) || ' = ' || round(pg_total_relation_size('m3.read_array')::numeric / $PAGES) || ' bytes per page';
SELECT 'R2 head ' || pg_size_pretty(pg_total_relation_size('m3.read_head')) || ', per-object table ' || pg_size_pretty(pg_table_size('m3.read_target')) || ', its index ' || pg_size_pretty(pg_indexes_size('m3.read_target')) || ', total ' || pg_size_pretty(pg_total_relation_size('m3.read_head') + pg_total_relation_size('m3.read_target')) || ' = ' || round((pg_total_relation_size('m3.read_head') + pg_total_relation_size('m3.read_target'))::numeric / $PAGES) || ' bytes per page';
SELECT 'R3 total ' || pg_size_pretty(pg_total_relation_size('m3.read_condition')) || ' = ' || round(pg_total_relation_size('m3.read_condition')::numeric / $PAGES) || ' bytes per page';"
}
load() { # load <objects>: PAGES pages spread over the first <objects> objects
  local objects=$1
  run "TRUNCATE m3.read_array, m3.read_head, m3.read_target, m3.read_condition;
INSERT INTO m3.object (n) SELECT g FROM generate_series((SELECT max(n) + 1 FROM m3.object), $objects) g;
ANALYZE m3.object;" >/dev/null
  local t0=$(date +%s.%N)
  run "INSERT INTO m3.read_array (actor, operation, target_kind, target_ids, filter)
  SELECT 'user' || (g % 300), 'listFindings', 'finding', m3.page(1 + ((g::bigint * 7919) % ($objects - 50))::int), '{\"severity\":\"high\"}' FROM generate_series(1, $PAGES) g;" >/dev/null
  local t1=$(date +%s.%N)
  # the same reads in the second shape: the head keeps the number the array row has, so the two answers can be compared
  run "INSERT INTO m3.read_head (id, actor, operation, target_kind, filter) OVERRIDING SYSTEM VALUE SELECT id, actor, operation, target_kind, filter FROM m3.read_array ORDER BY id;
INSERT INTO m3.read_target SELECT a.id, t FROM m3.read_array a, unnest(a.target_ids) t;" >/dev/null
  local t2=$(date +%s.%N)
  run "INSERT INTO m3.read_condition (actor, operation, target_kind, filter, returned) SELECT actor, operation, target_kind, filter, 50 FROM m3.read_array;
VACUUM (ANALYZE) m3.read_array; VACUUM (ANALYZE) m3.read_head; VACUUM (ANALYZE) m3.read_target; VACUUM (ANALYZE) m3.read_condition;" >/dev/null
  awk -v a="$t0" -v b="$t1" -v c="$t2" 'BEGIN{printf "bulk load: R1 %.1f s, R2 %.1f s\n", b-a, c-b}'
}
who() {
  cat > gen/who-r1.sql <<SQL
\\set n random(100, $1 - 100)
SELECT count(*), count(DISTINCT actor) FROM m3.read_array WHERE target_ids @> ARRAY[(SELECT id FROM m3.object WHERE n = :n)];
SQL
  cat > gen/who-r2.sql <<SQL
\\set n random(100, $1 - 100)
SELECT count(*), count(DISTINCT h.actor) FROM m3.read_target t JOIN m3.read_head h ON h.id = t.read_id WHERE t.target_id = (SELECT id FROM m3.object WHERE n = :n);
SQL
  echo "R1 (GIN):   $(bench gen/who-r1.sql 1 5)"
  echo "R2 (btree): $(bench gen/who-r2.sql 1 5)"
  echo "one answer: R1 $(run "SELECT count(*) || ' reads by ' || count(DISTINCT actor) || ' people' FROM m3.read_array WHERE target_ids @> ARRAY[(SELECT id FROM m3.object WHERE n = 5000)]"), R2 $(run "SELECT count(*) || ' reads by ' || count(DISTINCT h.actor) || ' people' FROM m3.read_target t JOIN m3.read_head h ON h.id = t.read_id WHERE t.target_id = (SELECT id FROM m3.object WHERE n = 5000)")"
}
for objects in 100000 1000000; do
  echo "== size: $PAGES list pages of 50 objects each, over $objects objects (each object read about $((PAGES * 50 / objects)) times)"
  load $objects
  echo "-- as loaded, indexes in place during the load"
  sizes
  echo "== who saw one object (every read that returned it), $objects objects"
  who $objects
  run "REINDEX TABLE m3.read_array; REINDEX TABLE m3.read_target; REINDEX TABLE m3.read_head;" >/dev/null
  echo "-- after REINDEX"
  sizes
  run "SET max_parallel_maintenance_workers = 0; REINDEX INDEX m3.read_array_targets;" >/dev/null
  echo "-- the GIN index rebuilt by one process: $(run "SELECT pg_size_pretty(pg_relation_size('m3.read_array_targets'))")"
done
