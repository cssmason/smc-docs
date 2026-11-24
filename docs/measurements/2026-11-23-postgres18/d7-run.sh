#!/usr/bin/env bash
# D7 (FEAT-0009): task lists under a policy of zone only and under a policy of zone or group. One client, 3 s per cell.
set -euo pipefail
cd "$(dirname "$0")"; . ./lib.sh; mkdir -p gen
[ "${SKIP_SETUP:-0}" = 1 ] || psqlf d7-setup.sql >/dev/null 2>&1
OPEN="state IN ('open', 'in-progress', 'pending-confirmation')"
MINE="assignee_group_id = ANY ((SELECT coalesce(array_agg(g.id), '{}') FROM m7.assignee_group g WHERE g.group_ref IN (SELECT jsonb_array_elements_text(nullif(current_setting('app.groups', true), '')::jsonb)))::uuid[])"
mk() { # mk <file> <caller> <sql>
  printf "BEGIN;\nSET LOCAL ROLE m7_module;\nSELECT set_config('app.zones', zones, true), set_config('app.groups', groups, true) FROM m7.caller WHERE name = '%s';\n%s\nCOMMIT;\n" "$2" "$3" > "gen/$1.sql"
}
cell() { bench "gen/$1.sql" 1 "${SECS:-3}" | sed 's/ tps, / tps /'; }
run() { printf '%s\n' "$1" > "$STAGE/run.sql"; chmod a+r "$STAGE/run.sql"; { psqlm "-At -f $STAGE/run.sql" 2>&1 || true; } | grep -v -e '^BEGIN$' -e '^SET$' -e '^ROLLBACK$' -e '^$' | tail -1; }
SET="SELECT set_config('app.zones', zones, true) IS NOT NULL AND set_config('app.groups', groups, true) IS NOT NULL FROM m7.caller WHERE name ="

echo "== 1. how many unfinished tasks each caller sees (zone-only policy / zone-or-group policy)"
for c in analyst handler both; do
  echo "$c: $(run "BEGIN; SET LOCAL ROLE m7_module; $SET '$c'; SELECT (SELECT count(*) FROM m7.task_zone WHERE $OPEN) || ' / ' || (SELECT count(*) FROM m7.task_both WHERE $OPEN); ROLLBACK;")"
done
echo "no settings at all: $(run "BEGIN; SET LOCAL ROLE m7_module; SELECT (SELECT count(*) FROM m7.task_zone) || ' / ' || (SELECT count(*) FROM m7.task_both); ROLLBACK;")"

echo "== 2. the first page of unfinished tasks by due date, and three counts"
for q in list count overdue mine; do
  case $q in
    list)    S="SELECT id FROM %s WHERE $OPEN ORDER BY due_at, id LIMIT 50;";;
    count)   S="SELECT count(*) FROM (SELECT 1 FROM %s WHERE $OPEN LIMIT 10001) c;";;
    overdue) S="SELECT count(*) FROM (SELECT 1 FROM %s WHERE state IN ('open', 'in-progress') AND due_at < now() LIMIT 10001) c;";;
    mine)    S="SELECT id FROM %s WHERE $OPEN AND $MINE ORDER BY due_at, id LIMIT 50;";;
  esac
  for c in analyst handler both; do
    mk "$q-zone-$c" "$c" "$(printf "$S" m7.task_zone)"; mk "$q-both-$c" "$c" "$(printf "$S" m7.task_both)"
  done
done
printf '%-9s %-8s | %-22s %s\n' query caller "zone only" "zone or group"
for q in list count overdue mine; do
  for c in analyst handler both; do
    printf '%-9s %-8s | %-22s %s\n' "$q" "$c" "$(cell "$q-zone-$c")" "$(cell "$q-both-$c")"
  done
done

echo "== 3. what a member of the group may write under the zone-or-group policy (not a timing)"
ONE="(SELECT id FROM m7.task_both WHERE $OPEN ORDER BY due_at, id LIMIT 1)"
OTHER="(SELECT id FROM m7.assignee_group g WHERE g.group_ref NOT IN (SELECT jsonb_array_elements_text(current_setting('app.groups', true)::jsonb)) ORDER BY n LIMIT 1)"
echo "handler moves a task of the group on to in-progress:  $(run "BEGIN; SET LOCAL ROLE m7_module; $SET 'handler'; WITH u AS (UPDATE m7.task_both SET state = 'in-progress' WHERE id = $ONE RETURNING 1) SELECT count(*) || ' row changed' FROM u; ROLLBACK;")"
echo "handler gives the task to a group that is not theirs: $(run "BEGIN; SET LOCAL ROLE m7_module; $SET 'handler'; UPDATE m7.task_both SET assignee_group_id = $OTHER WHERE id = $ONE; ROLLBACK;")"
echo "analyst gives a task of a zone in scope to any group:  $(run "BEGIN; SET LOCAL ROLE m7_module; $SET 'analyst'; WITH u AS (UPDATE m7.task_both SET assignee_group_id = (SELECT id FROM m7.assignee_group ORDER BY n LIMIT 1) WHERE id = $ONE RETURNING 1) SELECT count(*) || ' row changed' FROM u; ROLLBACK;")"
