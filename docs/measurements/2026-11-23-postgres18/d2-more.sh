#!/usr/bin/env bash
# D2, second part: throughput of C and D, and a large batch in one transaction for each design.
set -euo pipefail
cd "$(dirname "$0")"; . ./lib.sh; mkdir -p gen
run() { printf '%s\n' "$1" > "$STAGE/run.sql"; chmod a+r "$STAGE/run.sql"; psqlm "-At -f $STAGE/run.sql"; }
psqlf d2-more.sql >/dev/null 2>&1
for v in c d; do cat > gen/audit-$v.sql <<SQL
\set id random(1, 10000)
BEGIN;
UPDATE m2.thing SET n = n + 1 WHERE id = :id;
SELECT m2.audit_write_$v('alice', 'updateThing', jsonb_build_object('n', jsonb_build_object('before', 1, 'after', 2)));
COMMIT;
SQL
done
echo "== writes per second, 5 s per cell"
printf '%-8s | %-34s | %-34s\n' clients "C: partitioned, tail row, advisory" "D: 60 partitions, tail from table"
for c in 1 2 4 8; do
  printf '%-8s | %-34s | %-34s\n' "$c" "$(bench gen/audit-c.sql $c 5)" "$(bench gen/audit-d.sql $c 5)"
done
echo "numbers without a gap: C $(run 'SELECT (max(seq) = count(*))::text FROM m2.audit_c2'), D $(run 'SELECT (max(seq) = count(*))::text FROM m2.audit_d')"
echo "chain verified (null = holds): C [$(run "SELECT m2.verify('m2.audit_c2')")], D [$(run "SELECT m2.verify('m2.audit_d')")]"
echo "== 100,000 audit records in one transaction"
echo "A (trigger, tail from table):    $(run "\\timing on
INSERT INTO m2.audit_a (actor, operation) SELECT 'ingest', 'importAssets' FROM generate_series(1, 100000);" | grep Time)"
echo "D (function, tail from table):   $(run "\\timing on
DO \$\$ BEGIN FOR i IN 1..100000 LOOP PERFORM m2.audit_write_d('ingest', 'importAssets', NULL); END LOOP; END \$\$;" | grep Time)"
echo "C (function, tail row), 10,000:  $(run "\\timing on
DO \$\$ BEGIN FOR i IN 1..10000 LOOP PERFORM m2.audit_write_c('ingest', 'importAssets', NULL); END LOOP; END \$\$;" | grep Time)"
echo "C (function, tail row), 20,000:  $(run "\\timing on
DO \$\$ BEGIN FOR i IN 1..20000 LOOP PERFORM m2.audit_write_c('ingest', 'importAssets', NULL); END LOOP; END \$\$;" | grep Time)"
echo "chain verified after the batches: A [$(run "SELECT m2.verify('m2.audit_a')")], C [$(run "SELECT m2.verify('m2.audit_c2')")], D [$(run "SELECT m2.verify('m2.audit_d')")]"
