#!/usr/bin/env bash
# D6 (FEAT-0007): reads and writes under the zone policy with a scope of every zone (what a background job needs),
# and three ways to keep a child table (addresses) inside the scope. One client, 3 s per cell.
set -euo pipefail
cd "$(dirname "$0")"; . ./lib.sh; mkdir -p gen
[ "${SKIP_SETUP:-0}" = 1 ] || psqlf d6-setup.sql >/dev/null 2>&1
mk() { # mk <file> <scope: zones in scope, or 0 for none> <sql>
  { printf '\\set b random(0, 99)\n\\set z random(0, 999)\nBEGIN;\nSET LOCAL ROLE m6_module;\n'
    [ "$2" = 0 ] || printf "SELECT set_config('app.zones', (SELECT zones FROM m6.scope_set WHERE n = %s), true);\n" "$2"
    printf '%s\nCOMMIT;\n' "$3"; } > "gen/$1.sql"
}
cell() { bench "gen/$1.sql" 1 "${SECS:-3}" | sed 's/ tps, / tps /'; }
IDS="ANY ((SELECT ids FROM m6.batch WHERE b = :b)::uuid[])"
PAGE="ANY ((SELECT ids FROM m6.page WHERE b = :b)::uuid[])"

echo "== 1. a batch of 1,000 assets by identifier: no policy, and the policy with every zone in scope (1,000 zones, a 37 kB setting)"
mk read-plain   0    "SELECT count(*) FROM m6.asset_plain WHERE id = $IDS;"
mk read-rls     1000 "SELECT count(*) FROM m6.asset_rls WHERE id = $IDS;"
mk upd-plain    0    "UPDATE m6.asset_plain SET name = name || '' WHERE id = $IDS;"
mk upd-rls      1000 "UPDATE m6.asset_rls SET name = name || '' WHERE id = $IDS;"
printf '%-34s %-22s %s\n' "" "no policy" "policy, every zone"
printf '%-34s %-22s %s\n' "read 1,000 by identifier"   "$(cell read-plain)" "$(cell read-rls)"
printf '%-34s %-22s %s\n' "update 1,000 by identifier" "$(cell upd-plain)"  "$(cell upd-rls)"

echo "== 2. the cost of only setting the scope: an empty transaction, with 20 zones and with 1,000"
mk noop-0 0 "SELECT 1;"; mk noop-20 20 "SELECT 1;"; mk noop-1000 1000 "SELECT 1;"
printf '%-34s %s\n' "no scope set" "$(cell noop-0)"
printf '%-34s %s\n' "scope of 20 zones" "$(cell noop-20)"
printf '%-34s %s\n' "scope of 1,000 zones" "$(cell noop-1000)"

echo "== 3. new assets with two addresses each, 1,000 assets per transaction"
INS_PLAIN="WITH a AS (INSERT INTO m6.asset_plain (zone_id, name) SELECT (SELECT id FROM m6.zone WHERE n = :z), 'new-' || g FROM generate_series(1, 1000) g RETURNING id)
INSERT INTO m6.address_plain (asset_id, address) SELECT id, '2001:db8:1::'::inet + k FROM a, generate_series(0, 1) k;"
INS_RLS="WITH a AS (INSERT INTO m6.asset_rls (zone_id, name) SELECT (SELECT id FROM m6.zone WHERE n = :z), 'new-' || g FROM generate_series(1, 1000) g RETURNING id, zone_id)
INSERT INTO m6.address_rls (asset_id, zone_id, address) SELECT id, zone_id, '2001:db8:1::'::inet + k FROM a, generate_series(0, 1) k;"
mk ins-plain 0 "$INS_PLAIN"; mk ins-rls 1000 "$INS_RLS"
printf '%-34s %s\n' "no policy, no zone on the address" "$(cell ins-plain)"
printf '%-34s %s\n' "policy on both, every zone"        "$(cell ins-rls)"

echo "== 4. moving 1,000 assets to another zone (2,000 address rows follow through the foreign key in the second row)"
mk move-plain 0    "UPDATE m6.asset_plain SET zone_id = (SELECT id FROM m6.zone WHERE n = :z) WHERE id = $IDS;"
mk move-rls   1000 "UPDATE m6.asset_rls SET zone_id = (SELECT id FROM m6.zone WHERE n = :z) WHERE id = $IDS;"
printf '%-34s %s\n' "no policy, no zone on the address" "$(cell move-plain)"
printf '%-34s %s\n' "policy on both, every zone"        "$(cell move-rls)"

echo "== 5. the addresses of one page of 50 assets, caller's scope 20 zones"
mk page-plain 20 "SELECT count(*) FROM m6.address_plain WHERE asset_id = $PAGE;"
mk page-join  20 "SELECT count(*) FROM m6.address_plain x JOIN m6.asset_rls a ON a.id = x.asset_id WHERE x.asset_id = $PAGE;"
mk page-rls   20 "SELECT count(*) FROM m6.address_rls WHERE asset_id = $PAGE;"
mk page-sub   20 "SELECT count(*) FROM m6.address_sub WHERE asset_id = $PAGE;"
printf '%-52s %s\n' "address table without a policy, no join (unsafe)" "$(cell page-plain)"
printf '%-52s %s\n' "address table without a policy, joined to the asset" "$(cell page-join)"
printf '%-52s %s\n' "address table with its own zone and policy"       "$(cell page-rls)"
printf '%-52s %s\n' "address table whose policy looks the asset up"    "$(cell page-sub)"

echo "== 6. which asset has this address: 100 lookups per transaction, caller's scope 20 zones"
LOOK="FROM generate_series(1, 100) g, LATERAL (SELECT '2001:db8::'::inet + (2 + (g * 2971 + :b * 7919) % 600000) AS addr) q"
mk look-join 20 "SELECT count(a.id) $LOOK LEFT JOIN m6.address_plain x ON x.address = q.addr LEFT JOIN m6.asset_rls a ON a.id = x.asset_id;"
mk look-rls  20 "SELECT count(x.asset_id) $LOOK LEFT JOIN m6.address_rls x ON x.address = q.addr;"
mk look-sub  20 "SELECT count(x.asset_id) $LOOK LEFT JOIN m6.address_sub x ON x.address = q.addr;"
printf '%-52s %s\n' "address table without a policy, joined to the asset" "$(cell look-join)"
printf '%-52s %s\n' "address table with its own zone and policy"       "$(cell look-rls)"
printf '%-52s %s\n' "address table whose policy looks the asset up"    "$(cell look-sub)"

echo "== 7. what the rules do (not a timing)"
run() { printf '%s\n' "$1" > "$STAGE/run.sql"; chmod a+r "$STAGE/run.sql"; { psqlm "-At -f $STAGE/run.sql" 2>&1 || true; } | grep -v -e '^BEGIN$' -e '^SET$' -e '^ROLLBACK$' -e '^$' | tail -1; }
S20="SELECT set_config('app.zones', (SELECT zones FROM m6.scope_set WHERE n = 20), true) IS NOT NULL;"
OUT="(SELECT id FROM m6.zone z WHERE NOT z.id = ANY ((SELECT string_to_array(zones, ',')::uuid[] FROM m6.scope_set WHERE n = 20)::uuid[]) ORDER BY n LIMIT 1)"
ONE="(SELECT ids[1] FROM m6.page WHERE b = 0)"
echo "no scope set, assets visible:                                $(run "BEGIN; SET LOCAL ROLE m6_module; SELECT count(*) FROM m6.asset_rls; ROLLBACK;")"
echo "no scope set, addresses visible (own zone / looks asset up): $(run "BEGIN; SET LOCAL ROLE m6_module; SELECT (SELECT count(*) FROM m6.address_rls) || ' / ' || (SELECT count(*) FROM m6.address_sub); ROLLBACK;")"
echo "scope 20, move an asset to a zone outside the scope:         $(run "BEGIN; SET LOCAL ROLE m6_module; $S20 UPDATE m6.asset_rls SET zone_id = $OUT WHERE id = $ONE; ROLLBACK;")"
echo "scope 20, add an address with another zone than its asset:   $(run "BEGIN; SET LOCAL ROLE m6_module; $S20 INSERT INTO m6.address_rls (asset_id, zone_id, address) SELECT $ONE, (SELECT a.zone_id FROM m6.asset_rls a WHERE a.id <> $ONE AND a.zone_id <> (SELECT zone_id FROM m6.asset_rls WHERE id = $ONE) LIMIT 1), '2001:db8:2::1'; ROLLBACK;")"
echo "every zone in scope, move an asset: address rows that followed: $(run "BEGIN; SET LOCAL ROLE m6_module; SELECT set_config('app.zones', (SELECT zones FROM m6.scope_set WHERE n = 1000), true) IS NOT NULL; UPDATE m6.asset_rls SET zone_id = $OUT WHERE id = $ONE; SELECT count(*) FROM m6.address_rls WHERE asset_id = $ONE AND zone_id = $OUT; ROLLBACK;")"
