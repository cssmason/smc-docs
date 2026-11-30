#!/usr/bin/env bash
# D14 (FEAT-0017): a set of changes to controls that is handed in and decided as one. Checks first: the members
# follow their set, what the database refuses by itself, and what two overlapping sets do when they are handed
# in at the same moment. Then how long the steps take for a set of 200 entries.
# One client unless said otherwise, 3 s per cell.
set -euo pipefail
cd "$(dirname "$0")"; . ./lib.sh; mkdir -p gen
[ "${SKIP_SETUP:-0}" = 1 ] || psqlf d14-setup.sql >/dev/null 2>&1
# run a snippet; print the error if there is one, the last line of output otherwise
run() {
  printf 'SET client_min_messages = warning;\n%s\n' "$1" > "$STAGE/run.sql"; chmod a+r "$STAGE/run.sql"
  local out; out=$({ psqlm "-At -f $STAGE/run.sql" 2>&1 || true; } | { grep -v -e '^BEGIN$' -e '^SET$' -e '^ROLLBACK$' -e '^COMMIT$' -e '^$' || true; })
  if grep -q 'ERROR:' <<<"$out"; then grep -m1 'ERROR:' <<<"$out" | sed -e 's/^.*ERROR: */refused: /'; else tail -1 <<<"$out"; fi
}
q() { psqlm "-At -c \"$1\""; }
A="BEGIN; SET LOCAL ROLE m10_module; SELECT set_config('app.actor', 'user-a', true) IS NOT NULL;"
B="BEGIN; SET LOCAL ROLE m10_module; SELECT set_config('app.actor', 'user-b', true) IS NOT NULL;"
MEMBERS="SELECT coalesce(string_agg(state || ' ' || n, ', ' ORDER BY state), 'none') FROM (SELECT state, count(*) AS n FROM m10.control_change WHERE change_set_id ="

echo "== 0. what there is"
q "SELECT count(*) || ' controls, a definition of ' || round(avg(length(definition::text))) || ' characters' FROM m10.control"
q "SELECT jsonb_array_length(m10.entries(0)) || ' entries in the document of one set, ' || round(length(m10.entries(0)::text) / 1024.0) || ' kB as text'"

echo "== 1. a set and its members"
S=$(run "$A SELECT m10.create_set('first', m10.entries(0)); COMMIT;")
echo "made from 200 entries: $(q "SELECT new_control_count || ' new controls, ' || changed_control_count || ' changed, ' || unchanged_count || ' left out because they say what is in force; ' || entry_count || ' members' FROM m10.control_change_set WHERE id = '$S'")"
echo "its members: $(q "$MEMBERS '$S' GROUP BY state) t")"
echo "which parts the changed ones change: $(q "SELECT string_agg(parts || ' in ' || n, '; ') FROM (SELECT array_to_string(changed_parts, '+') AS parts, count(*) AS n FROM m10.control_change WHERE change_set_id = '$S' AND control_id IS NOT NULL GROUP BY 1) t")"
echo "the set is handed in (one UPDATE of the set): $(run "$A UPDATE m10.control_change_set SET state = 'proposed', submitted_at = now() WHERE id = '$S'; $MEMBERS '$S' GROUP BY state) t; COMMIT;")"
ONE=$(q "SELECT id FROM m10.control_change WHERE change_set_id = '$S' AND set_position = 0")
echo "one member moved by itself: $(run "$B UPDATE m10.control_change SET state = 'approved', decided_by = 'user-b' WHERE id = '$ONE'; ROLLBACK;")"
echo "one member thrown away by itself: $(run "$A WITH d AS (DELETE FROM m10.control_change WHERE id = '$ONE' RETURNING 1) SELECT count(*) || ' row deleted: the database lets a member go, the code must not' FROM d; ROLLBACK;")"
echo "one member taken out of its set: $(run "$A WITH u AS (UPDATE m10.control_change SET change_set_id = NULL, set_position = NULL WHERE id = '$ONE' RETURNING 1) SELECT count(*) || ' row changed: the database lets a member leave, the code must not' FROM u; ROLLBACK;")"
echo "the set is taken back: $(run "$A UPDATE m10.control_change_set SET state = 'draft', submitted_at = NULL WHERE id = '$S'; $MEMBERS '$S' GROUP BY state) t; COMMIT;")"
CID=$(q "SELECT id FROM m10.control WHERE code = 'GR-CFG-0400'")
echo "a change that belongs to no set moves by itself: $(run "$A INSERT INTO m10.control_change (control_id, base_version, definition) VALUES ('$CID', 0, '{}'); UPDATE m10.control_change SET state = 'proposed' WHERE control_id = '$CID' AND change_set_id IS NULL RETURNING 'draft, then ' || state; ROLLBACK;")"

echo "== 2. what the database refuses by itself"
C1=$(q "SELECT control_id FROM m10.control_change WHERE change_set_id = '$S' AND set_position = 5")
run "SET ROLE m10_owner; INSERT INTO m10.control_change (control_id, base_version, definition, state, created_by) VALUES ('$C1', 0, '{}', 'proposed', 'user-c');" >/dev/null
echo "a control of the set already has a change waiting; the set is handed in: $(run "$A UPDATE m10.control_change_set SET state = 'proposed' WHERE id = '$S'; COMMIT;")"
echo "after that, the set and its members: $(q "SELECT state FROM m10.control_change_set WHERE id = '$S'"); $(q "$MEMBERS '$S' GROUP BY state) t")"
run "SET ROLE m10_owner; DELETE FROM m10.control_change WHERE control_id = '$C1' AND change_set_id IS NULL;" >/dev/null
echo "that change is gone; the set is handed in: $(run "$A UPDATE m10.control_change_set SET state = 'proposed', submitted_at = now() WHERE id = '$S' RETURNING state; COMMIT;")"
echo "while the set waits, a change to one of its controls is handed in: $(run "$B INSERT INTO m10.control_change (control_id, base_version, definition, state) VALUES ('$C1', 0, '{}', 'proposed'); ROLLBACK;")"
echo "while the set waits, a new control with a code of the set is handed in: $(run "$B INSERT INTO m10.control_change (code, definition, state) VALUES ('GR-NEW-0-001', '{}', 'proposed'); ROLLBACK;")"
echo "while the set waits, drafts for its controls are still made: $(run "$B WITH i AS (INSERT INTO m10.control_change (control_id, base_version, definition) VALUES ('$C1', 0, '{}') RETURNING 1) SELECT count(*) || ' draft' FROM i; ROLLBACK;")"
echo "the author approves their own set: $(run "$A SELECT m10.approve_set('$S', 'user-a', 'fine'); ROLLBACK;")"
echo "somebody else approves it: $(run "$B SELECT m10.approve_set('$S', 'user-b', 'fine') || ' members took effect'; COMMIT;")"
echo "after that, its members: $(q "$MEMBERS '$S' GROUP BY state) t"); decided by $(q "SELECT string_agg(DISTINCT decided_by, ',') FROM m10.control_change WHERE change_set_id = '$S'")"
echo "versions written: $(q "SELECT count(*) || ' (' || count(*) FILTER (WHERE number = 1) || ' first versions, ' || count(*) FILTER (WHERE number = 2) || ' second versions)' FROM m10.control_version")"
echo "the new controls exist: $(q "SELECT count(*) FROM m10.control WHERE code LIKE 'GR-NEW-0-%'") of 80; the changed ones moved on: $(q "SELECT count(*) FROM m10.control WHERE version = 1 AND active_version = 2") of 100"
echo "approved a second time: $(run "$B SELECT m10.approve_set('$S', 'user-b', 'again'); ROLLBACK;")"
echo "the same document once more: $(run "$A SELECT m10.create_set('again', m10.entries(0)) AS s \\gset
SELECT entry_count || ' members, ' || unchanged_count || ' left out' FROM m10.control_change_set WHERE id = :'s'; ROLLBACK;")"

echo "== 3. two sets that overlap, handed in at the same moment (100 pairs of sets of 22 members; each side takes first what the other takes last)"
printf "SELECT nextval(CASE :client_id WHEN 0 THEN 'm10.round_a' ELSE 'm10.round_b' END::regclass) AS r \\\\gset\nSELECT m10.race(:client_id, :r, :gate);\n" > gen/d14-race.sql
for gate in false true; do
  q "SELECT m10.prepare_race(100)" >/dev/null
  cp gen/d14-race.sql "$STAGE/"; chmod a+r "$STAGE/d14-race.sql"
  T0=$(date +%s.%N)
  as_pg "$PGBIN/pgbench -n -p $PGPORT -U $PGSUPER -f $STAGE/d14-race.sql -D gate=$gate -c 2 -j 2 -t 100 $MDB" >/dev/null 2>&1
  T1=$(date +%s.%N)
  [ "$gate" = true ] && name="one set at a time (an advisory lock for the length of the transaction)" || name="no lock of its own"
  echo "-- $name: $(awk -v a="$T0" -v b="$T1" 'BEGIN{printf "%.1f s for the 100 rounds", b - a}')"
  q "SELECT outcomes || ': ' || count(*) || ' rounds' FROM (SELECT r, string_agg(outcome, ' + ' ORDER BY outcome) AS outcomes FROM m10.race_log GROUP BY r) t GROUP BY outcomes ORDER BY outcomes"
  q "SELECT 'longest wait of one side: ' || max(waited_ms) || ' ms; median: ' || percentile_cont(0.5) WITHIN GROUP (ORDER BY waited_ms) || ' ms' FROM m10.race_log"
  q "SELECT count(*) FILTER (WHERE a.state = 'proposed' AND b.state = 'proposed') || ' pairs with both sets waiting, ' || count(*) FILTER (WHERE a.state = 'proposed' OR b.state = 'proposed') || ' pairs with one, ' || count(*) FILTER (WHERE a.state = 'draft' AND b.state = 'draft') || ' pairs with none' FROM m10.race_pair p JOIN m10.control_change_set a ON a.id = p.set_a JOIN m10.control_change_set b ON b.id = p.set_b"
  q "SELECT count(*) || ' members whose state is not the state of their set' FROM m10.control_change ch JOIN m10.control_change_set s ON s.id = ch.change_set_id WHERE ch.state <> s.state"
done
q "SELECT m10.prepare_race(0)" >/dev/null

echo "== 4. how long the steps take, a set of 200 entries (180 members)"
q "CREATE TABLE IF NOT EXISTS m10.doc (d jsonb); TRUNCATE m10.doc; INSERT INTO m10.doc SELECT m10.entries(200); GRANT SELECT ON m10.doc TO m10_module" >/dev/null
D=$(run "$A SELECT m10.create_set('draft for timing', (SELECT d FROM m10.doc)); COMMIT;")
P=$(run "$A SELECT m10.create_set('waiting for timing', m10.entries(400)); COMMIT;")
run "$A UPDATE m10.control_change_set SET state = 'proposed', submitted_at = now() WHERE id = '$P'; COMMIT;" >/dev/null
q "VACUUM (ANALYZE) m10.control_change" >/dev/null; q "VACUUM (ANALYZE) m10.control_change_set" >/dev/null
mk() { printf "BEGIN;\nSET LOCAL ROLE m10_module;\nSELECT set_config('app.actor', '%s', true);\n%s\nROLLBACK;\n" "$2" "$3" > "gen/$1.sql"; }
cell() { bench "gen/$1.sql" 1 "${SECS:-3}" | sed 's/ tps, / tps /'; }
mk d14-create  user-a "SELECT m10.create_set('timing', (SELECT d FROM m10.doc));"
mk d14-submit  user-a "UPDATE m10.control_change_set SET state = 'proposed', submitted_at = now(), version = version + 1 WHERE id = '$D';"
mk d14-recheck user-a "SELECT count(*) FROM m10.control_change ch LEFT JOIN m10.control c ON c.id = ch.control_id WHERE ch.change_set_id = '$D' AND (c.status = 'retired' OR c.version <> ch.base_version OR EXISTS (SELECT 1 FROM m10.control_change o WHERE o.state = 'proposed' AND o.id <> ch.id AND (o.control_id = ch.control_id OR o.code = ch.code)) OR (ch.code IS NOT NULL AND EXISTS (SELECT 1 FROM m10.control x WHERE x.code = ch.code)));"
mk d14-approve user-b "SELECT m10.approve_set('$P', 'user-b', 'fine');"
mk d14-reject  user-b "UPDATE m10.control_change_set SET state = 'rejected', decided_by = 'user-b', decided_at = now(), decision_comment = 'no' WHERE id = '$P';"
mk d14-delete  user-a "DELETE FROM m10.control_change_set WHERE id = '$D';"
ENTRY="SELECT ch.set_position, ch.id, coalesce(c.code, ch.code), ch.definition ->> 'name', ch.changed_parts,
  CASE WHEN jsonb_array_length(ch.definition -> 'checks') = 0 OR NOT ((ch.definition ->> 'isBoundEverywhere')::boolean OR coalesce(c.bound_zone_count, 0) > 0) THEN 'none'
       WHEN ch.definition ->> 'mode' = 'observe' THEN 'observe' ELSE 'enforce' END AS on_approval
  FROM m10.control_change ch LEFT JOIN m10.control c ON c.id = ch.control_id WHERE ch.change_set_id = '$P'"
mk d14-entries user-b "SELECT count(*) FROM ($ENTRY ORDER BY ch.set_position LIMIT 50) t;"
mk d14-effect  user-b "SELECT on_approval, count(*) FROM ($ENTRY) t GROUP BY on_approval;"
for c in "create:make the draft set out of the document (compare 200, write 180)" "recheck:before handing in, look at every member for what would block it" "submit:hand it in (the set is moved, 180 members follow)" "approve:approve it (180 controls made or changed, 180 versions written)" "reject:reject it" "delete:throw the draft away" "entries:one page of 50 entries with what approving each would start" "effect:the three numbers of what approving would start"; do
  printf '%-82s %s\n' "${c#*:}" "$(cell "d14-${c%%:*}")"
done
echo "what approving would start, the waiting set: $(q "SELECT string_agg(on_approval || ' ' || n, ', ' ORDER BY on_approval) FROM (SELECT on_approval, count(*) AS n FROM ($ENTRY) t GROUP BY on_approval) u")"
