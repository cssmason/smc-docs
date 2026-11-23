#!/usr/bin/env bash
# D3 (AUDIT-Q04, AUDIT-Q05): cost of recording a list page of 50 objects, three ways; size; "who saw this object".
set -euo pipefail
cd "$(dirname "$0")"; . ./lib.sh; mkdir -p gen
run() { printf '%s\n' "$1" > "$STAGE/run.sql"; chmod a+r "$STAGE/run.sql"; psqlm "-At -f $STAGE/run.sql"; }
psqlf d3-setup.sql >/dev/null 2>&1
pre='\set s random(1, 99950)
\set u random(1, 300)'
printf '%s\nBEGIN;\nSELECT count(*) FROM m3.object WHERE n BETWEEN :s AND :s + 49;\nCOMMIT;\n' "$pre" > gen/read-none.sql
printf "%s\nBEGIN;\nSELECT count(*) FROM m3.object WHERE n BETWEEN :s AND :s + 49;\nINSERT INTO m3.read_array (actor, operation, target_kind, target_ids, filter) VALUES ('user' || :u, 'listFindings', 'finding', m3.page(:s), '{\"severity\":\"high\"}');\nCOMMIT;\n" "$pre" > gen/read-r1.sql
printf "%s\nBEGIN;\nSELECT count(*) FROM m3.object WHERE n BETWEEN :s AND :s + 49;\nSELECT m3.write_r2('user' || :u, m3.page(:s));\nCOMMIT;\n" "$pre" > gen/read-r2.sql
printf "%s\nBEGIN;\nSELECT count(*) FROM m3.object WHERE n BETWEEN :s AND :s + 49;\nINSERT INTO m3.read_condition (actor, operation, target_kind, filter, returned) VALUES ('user' || :u, 'listFindings', 'finding', '{\"severity\":\"high\"}', 50);\nCOMMIT;\n" "$pre" > gen/read-r3.sql
for v in r1 r2 r3; do sed 's/^BEGIN;$/BEGIN;\nSET LOCAL synchronous_commit = off;/' gen/read-$v.sql > gen/read-$v-async.sql; done

echo "== one list page of 50 objects per transaction: the read alone, and the read plus its record. 5 s per cell"
printf '%-8s | %-20s | %-22s | %-22s | %-22s\n' clients "read only" "R1 array + GIN" "R2 row per object" "R3 condition only"
for c in 1 4 8; do
  printf '%-8s | %-20s | %-22s | %-22s | %-22s\n' "$c" "$(bench gen/read-none.sql $c 5)" "$(bench gen/read-r1.sql $c 5)" "$(bench gen/read-r2.sql $c 5)" "$(bench gen/read-r3.sql $c 5)"
done
echo "== the same, the record written without waiting for the disk (synchronous_commit off for that transaction)"
printf '%-8s | %-22s | %-22s | %-22s\n' clients "R1 array + GIN" "R2 row per object" "R3 condition only"
for c in 1 8; do
  printf '%-8s | %-22s | %-22s | %-22s\n' "$c" "$(bench gen/read-r1-async.sql $c 5)" "$(bench gen/read-r2-async.sql $c 5)" "$(bench gen/read-r3-async.sql $c 5)"
done

./d3-size.sh
