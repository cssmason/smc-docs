#!/usr/bin/env bash
# D13, one more question (FEAT-0016): fifty findings by their ids, the way the list of evaluation results asks
# which of its rows have a task. Written as a list of ids the planner may walk the index that starts with the zone
# and check the ids as it goes, which reads every row of the caller's zones; written as one lookup for each id it
# cannot. Runs on what d13-run.sh leaves behind (half of the findings in tasks; the table with ten times the rows).
# One client, 3 s per cell.
set -euo pipefail
cd "$(dirname "$0")"; . ./lib.sh; mkdir -p gen
one() { psqlm "-At -c \"$1\""; }
cell() { bench "gen/$1.sql" 1 "${SECS:-3}" | sed 's/ tps, / tps /'; }
mk() { printf "BEGIN;\nSET LOCAL ROLE m9_module;\n%bSELECT set_config('app.zones', zones, true) FROM m9.caller WHERE name = '%s';\n%s\nCOMMIT;\n" "$4" "$2" "$3" > "gen/$1.sql"; }
Z40=$(one "SELECT id FROM m9.zone WHERE n = 40")
COLS="t.finding_id, t.finding_kind, t.zone_id, t.asset_id, t.subject_id, t.title, t.severity_rank, t.severity_source, t.first_seen_at, t.counted_from_at, t.due_at, t.task_id"
page() { echo "SELECT p.*, (SELECT a.name FROM m9.pub_asset a WHERE a.id = p.asset_id), (SELECT k.number FROM m9.task k WHERE k.id = p.task_id) FROM ($1) p ORDER BY p.finding_id;"; }
for tb in tracked_finding tracked_big; do
  IDS=$(one "SELECT string_agg(quote_literal(finding_id), ',') FROM (SELECT finding_id FROM m9.$tb WHERE zone_id = '$Z40' ORDER BY finding_id LIMIT 50) t")
  echo "== $(one "SELECT count(*) FROM m9.$tb") rows ($tb)"
  printf '%-58s' ""; for c in one twenty hundred all; do printf '%-22s' "$c"; done; echo
  for c in one twenty hundred all; do
    mk "d13m-list-$tb-$c"    "$c" "$(page "SELECT $COLS FROM m9.$tb t WHERE t.finding_id = ANY (ARRAY[$IDS]::uuid[])")" ""
    mk "d13m-listoff-$tb-$c" "$c" "$(page "SELECT $COLS FROM m9.$tb t WHERE t.finding_id = ANY (ARRAY[$IDS]::uuid[])")" "SET LOCAL enable_bitmapscan = off;\n"
    mk "d13m-each-$tb-$c"    "$c" "$(page "SELECT t.* FROM unnest(ARRAY[$IDS]::uuid[]) i(id) CROSS JOIN LATERAL (SELECT $COLS FROM m9.$tb t WHERE t.finding_id = i.id) t")" ""
  done
  for q in list listoff each; do
    case $q in list) n="as a list of ids";; listoff) n="as a list of ids, bitmap scans off";; each) n="one lookup for each id";; esac
    printf '%-58s' "$n"; for c in one twenty hundred all; do printf '%-22s' "$(cell "d13m-$q-$tb-$c")"; done; echo
  done
done
