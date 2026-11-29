#!/usr/bin/env bash
# D9 (FEAT-0010): the task numbers of a dashboard, counted when they are asked for, on the 600,000 tasks of D7
# (run d7-setup.sql first) under the policy of zone or group. Exact counts, in all and by one dimension.
# One client, 3 s per cell.
set -euo pipefail
cd "$(dirname "$0")"; . ./lib.sh; mkdir -p gen
cat > "$STAGE/d9-prep.sql" <<'SQL'
SET client_min_messages = warning;
SET ROLE m7_owner;
DELETE FROM m7.caller WHERE name IN ('wide', 'all');
WITH zs AS (SELECT id, row_number() OVER (ORDER BY n) AS rn FROM m7.zone)
INSERT INTO m7.caller (name, zones, groups)
SELECT 'wide', string_agg(id::text, ',') FILTER (WHERE rn % 2 = 0), '[]' FROM zs
UNION ALL SELECT 'all', string_agg(id::text, ','), '[]' FROM zs;
DROP INDEX IF EXISTS m7.task_both_open_dims;
RESET ROLE;
SQL
chmod a+r "$STAGE/d9-prep.sql"; psqlm "-f $STAGE/d9-prep.sql" >/dev/null
OPEN="state IN ('open', 'in-progress', 'pending-confirmation')"
LATE="state IN ('open', 'in-progress') AND due_at < now()"
SOON="state IN ('open', 'in-progress') AND due_at >= now() AND due_at < now() + interval '7 days'"
mk() { printf "BEGIN;\nSET LOCAL ROLE m7_module;\nSELECT set_config('app.zones', zones, true), set_config('app.groups', groups, true) FROM m7.caller WHERE name = '%s';\n%s\nCOMMIT;\n" "$2" "$3" > "gen/$1.sql"; }
cell() { bench "gen/$1.sql" 1 "${SECS:-3}" | sed 's/ tps, / tps /'; }
run() { printf '%s\n' "$1" > "$STAGE/run.sql"; chmod a+r "$STAGE/run.sql"; { psqlm "-At -f $STAGE/run.sql" 2>&1 || true; } | grep -v -e '^BEGIN$' -e '^SET$' -e '^ROLLBACK$' -e '^$' | tail -1; }
SET="SELECT set_config('app.zones', zones, true) IS NOT NULL AND set_config('app.groups', groups, true) IS NOT NULL FROM m7.caller WHERE name ="
CALLERS="analyst handler wide all"
for c in $CALLERS; do
  mk "d9-open-$c"     "$c" "SELECT count(*) FROM m7.task_both WHERE $OPEN;"
  mk "d9-late-$c"     "$c" "SELECT count(*) FROM m7.task_both WHERE $LATE;"
  mk "d9-soon-$c"     "$c" "SELECT count(*) FROM m7.task_both WHERE $SOON;"
  mk "d9-bygroup-$c"  "$c" "SELECT assignee_group_id, count(*) FROM m7.task_both WHERE $OPEN GROUP BY 1;"
  mk "d9-byprio-$c"   "$c" "SELECT priority, count(*) FROM m7.task_both WHERE $LATE GROUP BY 1;"
  mk "d9-byzone-$c"   "$c" "SELECT zone_id, count(*) FROM m7.task_both WHERE $OPEN GROUP BY 1;"
done
table() {
  printf '%-30s' ""; for c in $CALLERS; do printf '%-22s' "$c"; done; echo
  for q in open late soon bygroup byprio byzone; do
    case $q in open) n="unfinished";; late) n="overdue";; soon) n="due within 7 days";; bygroup) n="unfinished, by group";; byprio) n="overdue, by priority";; byzone) n="unfinished, by zone";; esac
    printf '%-30s' "$n"; for c in $CALLERS; do printf '%-22s' "$(cell "d9-$q-$c")"; done; echo
  done
}
echo "== 0. what each caller sees: unfinished / overdue / due within 7 days (of 600,000 tasks)"
for c in $CALLERS; do
  echo "$c: $(run "BEGIN; SET LOCAL ROLE m7_module; $SET '$c'; SELECT (SELECT count(*) FROM m7.task_both WHERE $OPEN) || ' / ' || (SELECT count(*) FROM m7.task_both WHERE $LATE) || ' / ' || (SELECT count(*) FROM m7.task_both WHERE $SOON); ROLLBACK;")"
done
echo "== 1. with the indexes of the list"
table
echo "== 2. with one more index over the unfinished tasks (zone_id, assignee_group_id, priority, due_at, state)"
printf "SET ROLE m7_owner;\nCREATE INDEX task_both_open_dims ON m7.task_both (zone_id, assignee_group_id, priority, due_at, state) WHERE state IN ('open', 'in-progress', 'pending-confirmation');\nRESET ROLE;\nVACUUM (ANALYZE) m7.task_both;\n" > "$STAGE/d9-idx.sql"; chmod a+r "$STAGE/d9-idx.sql"; psqlm "-f $STAGE/d9-idx.sql" >/dev/null
table
echo "the new index: $(psqlm "-At -c \"SELECT pg_size_pretty(pg_relation_size('m7.task_both_open_dims'))\"")"
printf "SET ROLE m7_owner;\nDROP INDEX m7.task_both_open_dims;\nDELETE FROM m7.caller WHERE name IN ('wide', 'all');\nRESET ROLE;\n" > "$STAGE/d9-done.sql"; chmod a+r "$STAGE/d9-done.sql"; psqlm "-f $STAGE/d9-done.sql" >/dev/null
