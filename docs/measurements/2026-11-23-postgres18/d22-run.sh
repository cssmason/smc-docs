#!/usr/bin/env bash
# D22 (FEAT-0034): which assets vulnerability scans reach and how long ago; on the assets of D16 and the findings of
# D21 (run d21-run.sh first).
# Asked: can the numbers of coverage (assets in use, scanned in the last 30 days, by a scan that logged in, longer
# ago, never) and the lists behind them be read by joining what core holds of an asset with one row vuln keeps for
# each asset a scan has reached (J), or must vuln keep a row for every asset in use (K), or are the numbers worked
# out now and then and kept (R); what does a batch of scan results cost; how long does the daily look for findings no
# scan has confirmed for 90 days take; and what does it cost to list and count the findings that look has ended.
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
  local a b t0 t1; sql "CHECKPOINT;" >/dev/null; a=$(lsn); t0=$(date +%s.%N); sql "$2" >/dev/null; t1=$(date +%s.%N); b=$(lsn)
  printf '%-92s %8.0f ms %10s WAL\n' "$1" "$(echo "($t1 - $t0) * 1000" | bc -l)" "$(one "SELECT pg_size_pretty(pg_wal_lsn_diff('$b', '$a'))")"
}
mk() { # mk <zones in scope> <sql>: a transaction as a module with that scope
  { printf 'BEGIN;\nSET LOCAL ROLE m16_module;\n'
    printf "SELECT set_config('app.zones', (SELECT zones FROM m16.scope_set WHERE n = %s), true);\n" "$1"
    printf '%s\nCOMMIT;\n' "$2"; } > gen/d22-cell.sql
}
cell() { bench gen/d22-cell.sql 1 "${SECS:-3}" | sed 's/.* tps, //; s/ ms//'; }
row() { local out="" n; for n in 0 1 20 100 1000; do mk "$n" "$2"; out="$out $(printf '%9s' "$(cell)")"; done; printf '%-78s%s\n' "$1" "$out"; }
head4() { printf '%-78s %9s %9s %9s %9s %9s\n' "$1 (ms per transaction)" "small" "1 zone" "20" "100" "1,000"; }
[ "${SKIP_SETUP:-0}" = 1 ] || psqlf d22-setup.sql >/dev/null

D30="now() - interval '30 days'"
NUMBERS="count(*) AS in_use, count(*) FILTER (WHERE s.last_scanned_at >= $D30) AS scanned, count(*) FILTER (WHERE s.last_authenticated_scan_at >= $D30) AS logged_in, count(*) FILTER (WHERE s.last_scanned_at < $D30) AS longer_ago, count(*) FILTER (WHERE s.last_scanned_at IS NULL) AS never"
J_FROM="m16.cov_asset a LEFT JOIN m16.asset_scan s ON s.asset_id = a.id WHERE a.lifecycle = 'in-use'"
K_FROM="m16.asset_coverage s WHERE true"
R_NUMBERS="sum(in_use) AS in_use, sum(scanned) AS scanned, sum(logged_in) AS logged_in, sum(longer_ago) AS longer_ago, sum(never) AS never"
REBUILD="DELETE FROM m16.zone_scan_coverage; INSERT INTO m16.zone_scan_coverage SELECT a.zone_id, a.asset_type, a.criticality_rank, $NUMBERS FROM $J_FROM GROUP BY 1, 2, 3;"

if part 0; then
echo "== 0. the data"
echo "assets: $(one "SELECT string_agg(lifecycle || ' ' || c, ', ' ORDER BY lifecycle) FROM (SELECT lifecycle, count(*) c FROM m16.cov_asset GROUP BY 1) t"); by type, in use: $(one "SELECT string_agg(asset_type || ' ' || c, ', ' ORDER BY c DESC) FROM (SELECT asset_type, count(*) c FROM m16.cov_asset WHERE lifecycle = 'in-use' GROUP BY 1) t")"
echo "of the assets in use: $(one "SELECT 'scanned in the last 30 days ' || count(*) FILTER (WHERE last_scanned_at >= $D30) || ', by a scan that logged in ' || count(*) FILTER (WHERE last_authenticated_scan_at >= $D30) || ', 30 to 90 days ago ' || count(*) FILTER (WHERE last_scanned_at < $D30 AND last_scanned_at >= now() - interval '90 days') || ', longer ago ' || count(*) FILTER (WHERE last_scanned_at < now() - interval '90 days') || ', never ' || count(*) FILTER (WHERE last_scanned_at IS NULL) FROM m16.asset_coverage")"
echo "rows: one for each asset a scan has reached $(one "SELECT count(*) FROM m16.asset_scan") ($(one "SELECT pg_size_pretty(pg_total_relation_size('m16.asset_scan'))") with indexes); one for every asset in use $(one "SELECT count(*) FROM m16.asset_coverage") ($(one "SELECT pg_size_pretty(pg_total_relation_size('m16.asset_coverage'))"))"
for n in 0 1 20 100 1000; do
  echo "scope of $n zones (0 is the zone with the fewest findings): $(one "SELECT count(*) || ' assets in use, ' || count(*) FILTER (WHERE s.asset_id IS NULL) || ' never scanned' FROM m16.cov_asset a LEFT JOIN m16.asset_scan s ON s.asset_id = a.id WHERE a.lifecycle = 'in-use' AND a.zone_id = ANY (string_to_array((SELECT zones FROM m16.scope_set WHERE n = $n), ',')::uuid[])")"
done
fi

if part 1; then
sql "BEGIN; $REBUILD COMMIT; VACUUM (ANALYZE) m16.zone_scan_coverage;" >/dev/null
echo "== 1. the numbers of coverage: assets in use, scanned in 30 days, by a scan that logged in, longer ago, never"
head4 "one row for the scope"
row "(J) the assets of core joined to the row of each scanned asset" "SELECT $NUMBERS FROM $J_FROM;"
row "(K) one row for every asset in use" "SELECT $NUMBERS FROM $K_FROM;"
row "(R) the numbers kept for each zone, type and criticality" "SELECT $R_NUMBERS FROM m16.zone_scan_coverage;"
head4 "by the type of asset"
row "(J)" "SELECT a.asset_type, $NUMBERS FROM $J_FROM GROUP BY 1;"
row "(K)" "SELECT s.asset_type, $NUMBERS FROM $K_FROM GROUP BY 1;"
row "(R)" "SELECT asset_type, $R_NUMBERS FROM m16.zone_scan_coverage GROUP BY 1;"
head4 "servers only"
row "(J)" "SELECT $NUMBERS FROM $J_FROM AND a.asset_type = 'server';"
row "(K)" "SELECT $NUMBERS FROM $K_FROM AND s.asset_type = 'server';"
row "(R)" "SELECT $R_NUMBERS FROM m16.zone_scan_coverage WHERE asset_type = 'server';"
head4 "critical assets only (a column core has, K has a copy without an index)"
row "(J)" "SELECT $NUMBERS FROM $J_FROM AND a.criticality_rank = 1;"
row "(K)" "SELECT $NUMBERS FROM $K_FROM AND s.criticality_rank = 1;"
row "(R)" "SELECT $R_NUMBERS FROM m16.zone_scan_coverage WHERE criticality_rank = 1;"
head4 "by zone, the 20 with the smallest share scanned in 30 days"
row "(J)" "SELECT a.zone_id, count(*) AS in_use, count(*) FILTER (WHERE s.last_scanned_at >= $D30) AS scanned FROM $J_FROM GROUP BY 1 ORDER BY (count(*) FILTER (WHERE s.last_scanned_at >= $D30))::float8 / count(*), 1 LIMIT 20;"
row "(K)" "SELECT s.zone_id, count(*) AS in_use, count(*) FILTER (WHERE s.last_scanned_at >= $D30) AS scanned FROM $K_FROM GROUP BY 1 ORDER BY (count(*) FILTER (WHERE s.last_scanned_at >= $D30))::float8 / count(*), 1 LIMIT 20;"
row "(R)" "SELECT zone_id, sum(in_use) AS in_use, sum(scanned) AS scanned FROM m16.zone_scan_coverage GROUP BY 1 ORDER BY sum(scanned)::float8 / sum(in_use), 1 LIMIT 20;"
echo "    rows kept: $(one "SELECT count(*) FROM m16.zone_scan_coverage"); the numbers of every zone by (J), (K) and (R): $(one "SELECT $NUMBERS FROM $J_FROM") | $(one "SELECT $NUMBERS FROM $K_FROM") | $(one "SELECT $R_NUMBERS FROM m16.zone_scan_coverage")"
fi

if part 2; then
echo "== 2. the lists: 51 assets"
head4 "never scanned, by name"
row "(J) the assets of core without a row" "SELECT a.id, a.name FROM m16.cov_asset a WHERE a.lifecycle = 'in-use' AND NOT EXISTS (SELECT 1 FROM m16.asset_scan s WHERE s.asset_id = a.id) ORDER BY a.name, a.id LIMIT 51;"
row "(K) by its own index, then the names from core" "SELECT a.id, a.name FROM (SELECT asset_id FROM m16.asset_coverage WHERE last_scanned_at IS NULL) k JOIN m16.cov_asset a ON a.id = k.asset_id ORDER BY a.name, a.id LIMIT 51;"
head4 "how many were never scanned, counted up to 10,001"
row "(J)" "SELECT count(*) FROM (SELECT 1 FROM m16.cov_asset a WHERE a.lifecycle = 'in-use' AND NOT EXISTS (SELECT 1 FROM m16.asset_scan s WHERE s.asset_id = a.id) LIMIT 10001) t;"
row "(K)" "SELECT count(*) FROM (SELECT 1 FROM m16.asset_coverage WHERE last_scanned_at IS NULL LIMIT 10001) t;"
head4 "not scanned for 30 days, the longest ago first"
row "(J) the rows of scanned assets by time, then core says which are in use" "SELECT s.asset_id, a.name, s.last_scanned_at FROM m16.asset_scan s JOIN m16.cov_asset a ON a.id = s.asset_id AND a.lifecycle = 'in-use' WHERE s.last_scanned_at < $D30 ORDER BY s.last_scanned_at, s.asset_id LIMIT 51;"
row "(K)" "SELECT s.asset_id, s.last_scanned_at FROM m16.asset_coverage s WHERE s.last_scanned_at < $D30 ORDER BY s.last_scanned_at, s.asset_id LIMIT 51;"
head4 "how many were not scanned for 30 days, counted up to 10,001"
row "(J)" "SELECT count(*) FROM (SELECT 1 FROM m16.asset_scan s JOIN m16.cov_asset a ON a.id = s.asset_id AND a.lifecycle = 'in-use' WHERE s.last_scanned_at < $D30 LIMIT 10001) t;"
row "(K)" "SELECT count(*) FROM (SELECT 1 FROM m16.asset_coverage s WHERE s.last_scanned_at < $D30 LIMIT 10001) t;"
head4 "never scanned, servers only, by name"
row "(J)" "SELECT a.id, a.name FROM m16.cov_asset a WHERE a.lifecycle = 'in-use' AND a.asset_type = 'server' AND NOT EXISTS (SELECT 1 FROM m16.asset_scan s WHERE s.asset_id = a.id) ORDER BY a.name, a.id LIMIT 51;"
head4 "the scan of one asset (the page of an asset)"
AID=$(one "SELECT asset_id FROM m16.asset_scan WHERE zone_id = (SELECT zones::uuid FROM m16.scope_set WHERE n = 1) ORDER BY asset_id LIMIT 1")
SCOPES_ONE() { local out="" n; for n in 1 1000; do mk "$n" "$1"; out="$out $(printf '%9s' "$(cell)")"; done; printf '%-78s%s\n' "one asset, in a scope of one zone and of every zone" "$out"; }
SCOPES_ONE "SELECT s.last_scanned_at, s.last_authenticated_scan_at FROM m16.asset_scan s WHERE s.asset_id = '$AID';"
fi

if part 3; then
echo "== 3. a batch of scan results: 10,000 assets scanned again (the row of each gets the new time)"
UPSERT() { echo "INSERT INTO m16.asset_scan AS t (asset_id, zone_id, last_scanned_at, last_authenticated_scan_at) SELECT asset_id, zone_id, now(), $1 FROM m16.scan_batch ORDER BY asset_id ON CONFLICT (asset_id) DO UPDATE SET last_scanned_at = EXCLUDED.last_scanned_at, last_authenticated_scan_at = coalesce(EXCLUDED.last_authenticated_scan_at, t.last_authenticated_scan_at);"; }
timed "  (J) one statement, none of the scans logged in" "$(UPSERT "NULL::timestamptz")"
timed "  (J) one statement, every scan logged in" "$(UPSERT "now()")"
timed "  (J) twenty statements of 500" "DO \$\$ BEGIN FOR i IN 0..19 LOOP INSERT INTO m16.asset_scan AS t (asset_id, zone_id, last_scanned_at, last_authenticated_scan_at) SELECT asset_id, zone_id, now(), NULL FROM (SELECT asset_id, zone_id, row_number() OVER (ORDER BY asset_id) AS rn FROM m16.scan_batch) b WHERE b.rn > i * 500 AND b.rn <= (i + 1) * 500 ORDER BY asset_id ON CONFLICT (asset_id) DO UPDATE SET last_scanned_at = EXCLUDED.last_scanned_at; COMMIT; END LOOP; END \$\$;"
timed "  (K) the same 10,000 in the table of every asset, one statement" "UPDATE m16.asset_coverage c SET last_scanned_at = now() FROM m16.scan_batch b WHERE c.asset_id = b.asset_id;"
timed "  (R) the kept numbers worked out again for every zone" "BEGIN; $REBUILD COMMIT;"
echo "     afterwards: scanned in the last 30 days, (J) $(one "SELECT count(*) FROM m16.asset_scan s JOIN m16.cov_asset a ON a.id = s.asset_id AND a.lifecycle = 'in-use' WHERE s.last_scanned_at >= $D30"), (K) $(one "SELECT count(*) FROM m16.asset_coverage WHERE last_scanned_at >= $D30") and (R) $(one "SELECT sum(scanned) FROM m16.zone_scan_coverage")"
sql "VACUUM (ANALYZE) m16.asset_scan; VACUUM (ANALYZE) m16.asset_coverage; VACUUM (ANALYZE) m16.zone_scan_coverage;" >/dev/null
fi

if part 4; then
echo "== 4. the daily look for open findings no scan has confirmed for 90 days (the column is not indexed)"
head4 "how many there are"
SCOPES_ALL() { mk 1000 "$2"; printf '%-78s %49s\n' "$1" "$(cell)"; }
SCOPES_ALL "read as a module whose scope is every zone" "SELECT count(*) FROM m16.finding_detail WHERE state = 'open' AND last_seen_at < now() - interval '90 days';"
echo "     open findings $(one "SELECT count(*) FROM m16.finding_detail WHERE state = 'open'"), of them not seen for 90 days $(one "SELECT count(*) FROM m16.finding_detail WHERE state = 'open' AND last_seen_at < now() - interval '90 days'"), for 30 days $(one "SELECT count(*) FROM m16.finding_detail WHERE state = 'open' AND last_seen_at < now() - interval '30 days'")"
fi

if part 5; then
echo "== 5. the findings ended because no scan confirmed them: $(one "SELECT count(*) FROM m16.finding_detail WHERE resolution = 'not-confirmed'") of $(one "SELECT count(*) FROM m16.finding_detail WHERE state = 'resolved'") resolved ones"
head4 "a page of them, the most severe first"
row "through an index that holds only them" "SELECT id FROM m16.finding_detail WHERE resolution = 'not-confirmed' ORDER BY severity_rank, first_seen_at, id LIMIT 51;"
head4 "how many, by severity"
row "through the same index" "SELECT severity_rank, count(*) FROM m16.finding_detail WHERE resolution = 'not-confirmed' GROUP BY 1;"
head4 "how many, by zone, the 20 with the most"
row "through the same index" "SELECT zone_id, count(*) FROM m16.finding_detail WHERE resolution = 'not-confirmed' GROUP BY 1 ORDER BY 2 DESC, 1 LIMIT 20;"
echo "the index: $(one "SELECT pg_size_pretty(pg_relation_size('m16.finding_not_confirmed'))")"
# the reasons go back, so that the next set finds the findings as this one found them
sql "UPDATE m16.finding_detail d SET resolution = w.resolution FROM m16.lapsed_was w WHERE d.id = w.id; DROP INDEX m16.finding_not_confirmed; DROP TABLE m16.lapsed_was; VACUUM (ANALYZE) m16.finding_detail;" >/dev/null
echo "findings with that reason afterwards: $(one "SELECT count(*) FROM m16.finding_detail WHERE resolution = 'not-confirmed'")"
fi
