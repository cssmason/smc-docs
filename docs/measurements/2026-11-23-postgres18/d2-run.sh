#!/usr/bin/env bash
# D2 (AUDIT-Q13, AUDIT-Q14): throughput of the two chains, the month boundary, tampering, archiving, and how long
# the queue is held when the audit record is not the last thing a transaction does.
set -euo pipefail
cd "$(dirname "$0")"; . ./lib.sh; mkdir -p gen
[ "${SKIP_SETUP:-0}" = 1 ] || psqlf d2-setup.sql >/dev/null 2>&1
run() { printf '%s\n' "$1" > "$STAGE/run.sql"; chmod a+r "$STAGE/run.sql"; psqlm "-At -f $STAGE/run.sql"; }
cat > gen/audit-a.sql <<'SQL'
\set id random(1, 10000)
BEGIN;
UPDATE m2.thing SET n = n + 1 WHERE id = :id;
INSERT INTO m2.audit_a (actor, operation, target_kind, target_id, changes) VALUES ('alice', 'updateThing', 'thing', NULL, jsonb_build_object('n', jsonb_build_object('before', 1, 'after', 2)));
COMMIT;
SQL
cat > gen/audit-b.sql <<'SQL'
\set id random(1, 10000)
BEGIN;
UPDATE m2.thing SET n = n + 1 WHERE id = :id;
SELECT m2.audit_write('alice', 'updateThing', 'thing', NULL, NULL, jsonb_build_object('n', jsonb_build_object('before', 1, 'after', 2)));
COMMIT;
SQL
cat > gen/no-audit.sql <<'SQL'
\set id random(1, 10000)
BEGIN;
UPDATE m2.thing SET n = n + 1 WHERE id = :id;
COMMIT;
SQL
echo "== writes per second: change one row and write its audit record, 5 s per cell"
printf '%-8s | %-22s | %-26s | %-28s\n' clients "no audit record" "A: trigger, advisory lock" "B: partitioned, tail row"
for c in 1 2 4 8; do
  printf '%-8s | %-22s | %-26s | %-28s\n' "$c" "$(bench gen/no-audit.sql $c 5)" "$(bench gen/audit-a.sql $c 5)" "$(bench gen/audit-b.sql $c 5)"
done
echo "rows written: A $(run 'SELECT count(*) FROM m2.audit_a'), B $(run 'SELECT count(*) FROM m2.audit_b')"
echo "numbers without a gap: A $(run 'SELECT (max(seq) = count(*))::text FROM m2.audit_a'), B $(run 'SELECT (max(seq) = count(*))::text FROM m2.audit_b')"
echo "chain verified (null = holds): A [$(run "SELECT m2.verify('m2.audit_a')")], B [$(run "SELECT m2.verify('m2.audit_b')")]"
echo "time to verify: A $(run "\\timing on
SELECT m2.verify('m2.audit_a') IS NULL" | grep Time), B $(run "\\timing on
SELECT m2.verify('m2.audit_b') IS NULL" | grep Time)"

echo "== tampering: change one record behind the triggers' back, then verify"
target=$(run "SELECT (max(seq) / 2) FROM m2.audit_b")
run "ALTER TABLE m2.audit_b DISABLE TRIGGER no_change; UPDATE m2.audit_b SET actor = 'mallory' WHERE seq = $target; ALTER TABLE m2.audit_b ENABLE TRIGGER no_change;" >/dev/null
echo "changed record $target; verify reports: $(run "SELECT m2.verify('m2.audit_b')")"
run "ALTER TABLE m2.audit_b DISABLE TRIGGER no_change; UPDATE m2.audit_b SET actor = 'alice' WHERE seq = $target; ALTER TABLE m2.audit_b ENABLE TRIGGER no_change;" >/dev/null
echo "put back; verify reports: [$(run "SELECT m2.verify('m2.audit_b')")]"
echo "an ordinary UPDATE is refused: $(run "UPDATE m2.audit_b SET actor = 'x' WHERE seq = 1" 2>&1 | grep -o 'audit records are append-only' | head -1)"

echo "== the month boundary: two records either side of midnight on the first, written through the function"
run "SELECT m2.audit_write('system', 'boundaryTest', NULL, NULL, NULL, NULL, '2026-11-30 23:59:59.999999+00'); SELECT m2.audit_write('system', 'boundaryTest', NULL, NULL, NULL, NULL, '2026-12-01 00:00:00+00');" >/dev/null
run "SELECT tableoid::regclass || ' seq ' || seq FROM m2.audit_b WHERE operation = 'boundaryTest' ORDER BY seq"
echo "chain across the two partitions: [$(run "SELECT m2.verify('m2.audit_b')")]"

echo "== a BEFORE INSERT trigger that sets the time itself, on the partitioned table (the ADR's wording, taken literally)"
run "CREATE TABLE m2.audit_c (LIKE m2.audit_b) PARTITION BY RANGE (occurred_at);
CREATE TABLE m2.audit_c_y2026m10 PARTITION OF m2.audit_c FOR VALUES FROM ('2026-10-01+00') TO ('2026-11-01+00');
CREATE TABLE m2.audit_c_y2026m11 PARTITION OF m2.audit_c FOR VALUES FROM ('2026-11-01+00') TO ('2026-12-01+00');
CREATE FUNCTION m2.audit_c_time() RETURNS trigger LANGUAGE plpgsql AS \$\$ BEGIN NEW.occurred_at := '2026-11-15+00'; RETURN NEW; END \$\$;
CREATE TRIGGER set_time BEFORE INSERT ON m2.audit_c FOR EACH ROW EXECUTE FUNCTION m2.audit_c_time();" >/dev/null
echo "row sent with an October time, trigger changes it to November: $(run "INSERT INTO m2.audit_c VALUES (1, '2026-10-31 23:59:59+00', 'a', 'o', NULL, NULL, NULL, NULL, '\\x00', 'sha256', '\\x00')" 2>&1 | grep -o 'ERROR:.*' | head -1)"

echo "== archiving: detach the oldest month that has rows, keep its last hash as the anchor, verify the rest from it"
first_part=$(run "SELECT tableoid::regclass FROM m2.audit_b ORDER BY seq LIMIT 1")
anchor=$(run "SELECT seq || ' ' || encode(hash, 'hex') FROM $first_part ORDER BY seq DESC LIMIT 1")
run "ALTER TABLE m2.audit_b DETACH PARTITION $first_part" >/dev/null
aseq=${anchor%% *}; ahash=${anchor##* }
echo "detached $first_part (its last record: $aseq); rows left: $(run 'SELECT count(*) FROM m2.audit_b')"
echo "verify the rest from the anchor: [$(run "SELECT m2.verify('m2.audit_b', $aseq + 1, decode('$ahash', 'hex'))")]"
echo "verify the rest without the anchor (expected: the first record left): $(run "SELECT m2.verify('m2.audit_b')")"
run "ALTER TABLE m2.audit_b ATTACH PARTITION $first_part FOR VALUES FROM ('2026-11-01+00') TO ('2026-12-01+00')" >/dev/null 2>&1 || true

echo "== AUDIT-Q14: how long another writer waits"
cat > "$STAGE/hold-first.sql" <<'SQL'
BEGIN; SELECT m2.audit_write('batch', 'auditFirst', NULL, NULL, NULL, NULL) IS NULL; SELECT pg_sleep(2); COMMIT;
SQL
cat > "$STAGE/hold-last.sql" <<'SQL'
BEGIN; SELECT pg_sleep(2); SELECT m2.audit_write('batch', 'auditLast', NULL, NULL, NULL, NULL) IS NULL; COMMIT;
SQL
cat > "$STAGE/other.sql" <<'SQL'
\timing on
SELECT m2.audit_write('other', 'oneWrite', NULL, NULL, NULL, NULL) IS NULL;
SQL
chmod a+r "$STAGE"/hold-*.sql "$STAGE/other.sql"
for order in first last; do
  psqlm "-f $STAGE/hold-$order.sql" >/dev/null &
  sleep 0.5
  t=$(psqlm "-f $STAGE/other.sql" | grep Time)
  wait
  echo "a 2 s transaction writes its audit record $order: another writer's single write took $t"
done

echo "== one transaction that writes 100,000 audit records (a batch recorded per object)"
run "\\timing on
DO \$\$ BEGIN FOR i IN 1..100000 LOOP PERFORM m2.audit_write('ingest', 'importAssets', 'asset', NULL, NULL, NULL); END LOOP; END \$\$;" | grep Time
echo "chain after everything: [$(run "SELECT m2.verify('m2.audit_b')")] rows $(run 'SELECT count(*) FROM m2.audit_b')"
