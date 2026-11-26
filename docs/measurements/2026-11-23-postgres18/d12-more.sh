#!/usr/bin/env bash
# D12, second part (FEAT-0015): the counts the kept counts cannot answer are counted from the results themselves.
# Results that could not be evaluated, by reason: with one more index that holds only those results.
# Results that rest on a stale configuration: through the snapshots, one device in ten stale.
# Runs on the data d12-run.sh leaves. One client, 3 s per cell.
set -euo pipefail
cd "$(dirname "$0")"; . ./lib.sh; mkdir -p gen
one() { psqlm "-At -c \"$1\""; }
cell() { bench "gen/$1.sql" 1 "${SECS:-3}" | sed 's/ tps, / tps /'; }
mk() { printf "BEGIN;\nSET LOCAL ROLE m9_module;\nSELECT set_config('app.zones', zones, true) FROM m9.caller WHERE name = '%s';\n%s\nCOMMIT;\n" "$2" "$3" > "gen/$1.sql"; }
cat > "$STAGE/d12-more.sql" <<'SQL'
SET ROLE m9_owner;
CREATE INDEX IF NOT EXISTS evaluation_result_error_reason_idx ON m9.evaluation_result (zone_id, error_reason, is_observed) WHERE outcome = 'error';
ALTER TABLE m9.config_snapshot ADD COLUMN IF NOT EXISTS collected_at timestamptz;
RESET ROLE;
UPDATE m9.config_snapshot s SET collected_at = now() - CASE WHEN d.n % 10 = 0 THEN interval '9 days' ELSE interval '5 hours' END FROM m9.device d WHERE d.id = s.asset_id;
VACUUM (ANALYZE) m9.evaluation_result;
VACUUM (ANALYZE) m9.config_snapshot;
SQL
chmod a+r "$STAGE/d12-more.sql"; psqlm "-f $STAGE/d12-more.sql" >/dev/null 2>&1
echo "== 1. results that could not be evaluated, counted from the results with an index of their own"
echo "the index: $(one "SELECT pg_size_pretty(pg_relation_size('m9.evaluation_result_error_reason_idx'))"), for $(one "SELECT count(*) FROM m9.evaluation_result WHERE outcome = 'error'") results that could not be evaluated"
for c in one twenty hundred all; do
  mk "d12m-reason-$c" "$c" "SELECT error_reason, count(*) FROM m9.evaluation_result WHERE outcome = 'error' AND NOT is_observed GROUP BY 1 ORDER BY 2 DESC;"
  mk "d12m-zone-$c" "$c" "SELECT zone_id, count(*) FROM m9.evaluation_result WHERE outcome = 'error' AND NOT is_observed GROUP BY 1 ORDER BY 2 DESC LIMIT 10;"
  mk "d12m-onereason-$c" "$c" "SELECT count(*) FROM m9.evaluation_result WHERE outcome = 'error' AND NOT is_observed AND error_reason = 'parameter-missing';"
  mk "d12m-stale-$c" "$c" "SELECT count(*) FROM m9.config_snapshot s JOIN m9.evaluation_result r ON r.asset_id = s.asset_id WHERE s.collected_at < now() - interval '7 days';"
  mk "d12m-stalefail-$c" "$c" "SELECT count(*) FROM m9.config_snapshot s JOIN m9.evaluation_result r ON r.asset_id = s.asset_id WHERE s.collected_at < now() - interval '7 days' AND r.outcome = 'fail' AND NOT r.is_observed;"
done
printf '%-62s' ""; for c in one twenty hundred all; do printf '%-22s' "$c"; done; echo
for q in reason zone onereason; do
  case $q in reason) n="how many not evaluated, by reason";; zone) n="how many not evaluated, the 10 zones with most";; onereason) n="how many not evaluated for one reason";; esac
  printf '%-62s' "$n"; for c in one twenty hundred all; do printf '%-22s' "$(cell "d12m-$q-$c")"; done; echo
done
echo "== 2. results that rest on a stale configuration, counted through the snapshots (2,000 of 20,000 devices stale)"
printf '%-62s' ""; for c in one twenty hundred all; do printf '%-22s' "$c"; done; echo
for q in stale stalefail; do
  case $q in stale) n="how many results of devices with a stale configuration";; stalefail) n="how many of them fail";; esac
  printf '%-62s' "$n"; for c in one twenty hundred all; do printf '%-22s' "$(cell "d12m-$q-$c")"; done; echo
done
echo "what the callers count: $(for c in one twenty hundred all; do printf '%s ' "$(psqlm "-At -c \"BEGIN; SET LOCAL ROLE m9_module; SELECT set_config('app.zones', zones, true) IS NOT NULL FROM m9.caller WHERE name = '$c'; SELECT count(*) FROM m9.config_snapshot s JOIN m9.evaluation_result r ON r.asset_id = s.asset_id WHERE s.collected_at < now() - interval '7 days'; ROLLBACK;\"" | tail -1)"; done)"
