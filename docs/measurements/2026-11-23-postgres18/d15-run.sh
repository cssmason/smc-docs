#!/usr/bin/env bash
# D15 (FEAT-0026): tags and criticality on assets. Four ways to keep the tags of an asset (pairs only, an array on the
# asset row, a JSON array on the asset row, pairs that carry the zone of their asset): the list filtered by a tag, the
# total of that list, and what a change of tags costs. Then the counts by criticality, the list ordered by criticality,
# and one step of the pass that works every asset out again after a rule changed. One client, 3 s per cell, callers
# with 1, 20, 100 and 1,000 zones in scope. PARTS="5 6" runs only those parts. The writes come last: they move assets
# between zones, so the four ways no longer hold the same data afterwards.
set -euo pipefail
cd "$(dirname "$0")"; . ./lib.sh; mkdir -p gen
[ "${SKIP_SETUP:-0}" = 1 ] || psqlf d15-setup.sql >/dev/null 2>&1
part() { case " ${PARTS:-1 2 3 4 5 6} " in *" $1 "*) return 0 ;; *) return 1 ;; esac; }
tag() { psqlm "-At -c \"SELECT id FROM m15.tag WHERE n = $1\""; }
T1=$(tag 1); T4=$(tag 4)
T41=$(psqlm "-At -c \"INSERT INTO m15.tag (n, share) VALUES (41, 0) ON CONFLICT (n) DO UPDATE SET share = 0 RETURNING id\"" | head -1)
mk() { # mk <file> <zones in scope> <sql> [settings for the transaction: a name switches it off, name=value sets it]
  { printf '\\set b random(0, 99)\n\\set z random(0, 999)\nBEGIN;\nSET LOCAL ROLE m15_module;\n'
    printf "SELECT set_config('app.zones', (SELECT zones FROM m15.scope_set WHERE n = %s), true);\n" "$2"
    for s in ${4:-}; do case $s in *=*) printf 'SET LOCAL %s;\n' "${s/=/ = }" ;; *) printf 'SET LOCAL %s = off;\n' "$s" ;; esac; done
    printf '%s\nCOMMIT;\n' "$3"; } > "gen/$1.sql"
}
cell() { bench "gen/$1.sql" 1 "${SECS:-3}" | sed 's/.* tps, //; s/ ms//'; }
row() { # row <label> <sql> [settings]: one cell for each scope
  local out="" n
  for n in 1 20 100 1000; do mk "d15-cell" "$n" "$2" "${3:-}"; out="$out $(printf '%9s' "$(cell d15-cell)")"; done
  printf '%-58s%s\n' "$1" "$out"
}
one() { mk "d15-cell" 1000 "$2"; printf '%-58s %9s\n' "$1" "$(cell d15-cell)"; }
head4() { printf '%-58s %9s %9s %9s %9s\n' "$1 (ms per transaction)" "1 zone" "20" "100" "1,000"; }
run() { printf '%s\n' "$1" > "$STAGE/run.sql"; chmod a+r "$STAGE/run.sql"; { psqlm "-At -f $STAGE/run.sql" 2>&1 || true; } | grep -v -e '^BEGIN$' -e '^SET$' -e '^ROLLBACK$' -e '^$' -e '^t$'; }
scope() { echo "BEGIN; SET LOCAL ROLE m15_module; SELECT set_config('app.zones', (SELECT zones FROM m15.scope_set WHERE n = $1), true) IS NOT NULL;"; }
plan() { run "$(scope "$1") ${3:-} EXPLAIN (COSTS OFF) $2 ROLLBACK;" | grep -E 'Scan|Sort|Merge|Nested|Hash|SubPlan' | sed 's/^ *//; s/^-> *//' | head -4 | paste -sd'|' | sed 's/|/ | /g'; }
IDS="(SELECT unnest(ids) AS id FROM m15.fifty WHERE b = :b)"
page() { # page <way> <tag id>: the first page of the list, by name, written the plain way
  case $1 in
    join) echo "SELECT a.id FROM m15.asset_join a WHERE EXISTS (SELECT 1 FROM m15.asset_tag_join t WHERE t.asset_id = a.id AND t.tag_id = '$2') ORDER BY a.name, a.id LIMIT 50;" ;;
    arr)  echo "SELECT a.id FROM m15.asset_arr a WHERE a.tag_ids && ARRAY['$2']::uuid[] ORDER BY a.name, a.id LIMIT 50;" ;;
    json) echo "SELECT a.id FROM m15.asset_json a WHERE a.tag_ids ?| ARRAY['$2'] ORDER BY a.name, a.id LIMIT 50;" ;;
    zone) echo "SELECT a.id FROM m15.asset_zone a WHERE EXISTS (SELECT 1 FROM m15.asset_tag_zone t WHERE t.tag_id = '$2' AND t.zone_id = a.zone_id AND t.asset_id = a.id) ORDER BY a.name, a.id LIMIT 50;" ;;
  esac
}
total() { # total <way> <tag id> <limit>: how many match, counted up to the limit
  case $1 in
    join) echo "SELECT count(*) FROM (SELECT 1 FROM m15.asset_join a WHERE EXISTS (SELECT 1 FROM m15.asset_tag_join t WHERE t.asset_id = a.id AND t.tag_id = '$2') LIMIT $3) s;" ;;
    arr)  echo "SELECT count(*) FROM (SELECT 1 FROM m15.asset_arr a WHERE a.tag_ids && ARRAY['$2']::uuid[] LIMIT $3) s;" ;;
    json) echo "SELECT count(*) FROM (SELECT 1 FROM m15.asset_json a WHERE a.tag_ids ?| ARRAY['$2'] LIMIT $3) s;" ;;
    zone) echo "SELECT count(*) FROM (SELECT 1 FROM m15.asset_tag_zone WHERE tag_id = '$2' LIMIT $3) s;" ;;
  esac
}
# the two shapes the fourth way uses for a page: start from the pairs when few assets match, walk the assets by name when many do
from_pairs() { echo "SELECT a.id FROM (SELECT asset_id FROM m15.asset_tag_zone WHERE tag_id = '$1' LIMIT 2001) m CROSS JOIN LATERAL (SELECT a.id, a.name FROM m15.asset_zone a WHERE a.id = m.asset_id OFFSET 0) a ORDER BY a.name, a.id LIMIT 50;"; }
walk() { echo "SELECT a.id FROM m15.asset_zone a WHERE (SELECT true FROM m15.asset_tag_zone t WHERE t.tag_id = '$1' AND t.zone_id = a.zone_id AND t.asset_id = a.id LIMIT 1) ORDER BY a.name, a.id LIMIT 50;"; }
WALK_SET="enable_sort max_parallel_workers_per_gather=0"

if part 1; then
echo "== 1. the first page of assets that carry one tag, by name, written the plain way; the planner chooses"
head4 "tag on 30 % of the assets"
for w in join arr json zone; do row "  $w" "$(page $w "$T1")"; done
head4 "tag on 0.1 % of the assets"
for w in join arr json zone; do row "  $w" "$(page $w "$T4")"; done
fi

if part 2; then
echo "== 2. how many assets carry the tag, counted up to 10,001"
head4 "tag on 30 % of the assets"
for w in join arr json zone; do row "  $w" "$(total $w "$T1" 10001)"; done
head4 "tag on 0.1 % of the assets"
for w in join arr json zone; do row "  $w" "$(total $w "$T4" 10001)"; done
fi

if part 3; then
echo "== 3. criticality: the counts of each level, the count of the assets not rated, the first page by criticality"
head4 "asset table"
row "  count of each level, to the end" "SELECT criticality_rank, count(*) FROM m15.asset_join GROUP BY 1;"
row "  count of the assets not rated, to the end" "SELECT count(*) FROM m15.asset_join WHERE criticality_rank = 5;"
row "  first page by criticality then name" "SELECT id FROM m15.asset_join ORDER BY criticality_rank, name, id LIMIT 50;"
row "  the same page, walking the index that gives the order" "SELECT id FROM m15.asset_join ORDER BY criticality_rank, name, id LIMIT 50;" "$WALK_SET"
row "  first page of the critical and high ones, by name" "SELECT id FROM m15.asset_join WHERE criticality_rank IN (1, 2) ORDER BY name, id LIMIT 50;"
row "  the same page, walking the index that gives the order" "SELECT id FROM m15.asset_join WHERE criticality_rank IN (1, 2) ORDER BY name, id LIMIT 50;" "$WALK_SET"
fi

if part 4; then
echo "== 4. what the planner did and whether the four ways agree (not a timing)"
for n in 20 1000; do
  echo "assets with the 30 % tag, scope $n (join / arr / json / zone): $(run "$(scope $n) SELECT (SELECT count(*) FROM m15.asset_join a WHERE EXISTS (SELECT 1 FROM m15.asset_tag_join t WHERE t.asset_id = a.id AND t.tag_id = '$T1')) || ' / ' || (SELECT count(*) FROM m15.asset_arr WHERE tag_ids && ARRAY['$T1']::uuid[]) || ' / ' || (SELECT count(*) FROM m15.asset_json WHERE tag_ids ?| ARRAY['$T1']) || ' / ' || (SELECT count(*) FROM m15.asset_tag_zone WHERE tag_id = '$T1'); ROLLBACK;" | tail -1)"
done
echo "no scope set, assets / pairs of the fourth way visible: $(run "BEGIN; SET LOCAL ROLE m15_module; SELECT (SELECT count(*) FROM m15.asset_zone) || ' / ' || (SELECT count(*) FROM m15.asset_tag_zone); ROLLBACK;" | tail -1)"
for w in join arr json zone; do for t in "$T1" "$T4"; do for n in 1 1000; do
  echo "plan, $w, tag on $([ "$t" = "$T1" ] && echo '30 %' || echo '0.1 %'), scope $n: $(plan $n "$(page $w "$t")")"
done; done; done
echo "may an operator see a row before the policy has passed it (leakproof): $(run "SELECT string_agg(proname || ' ' || proleakproof, ', ' ORDER BY proname) FROM pg_proc WHERE proname IN ('arrayoverlap', 'jsonb_exists_any', 'uuid_eq');" | tail -1)"
echo "plan, arr, tag on 0.1 %, as the owner of the table (no policy): $(run "BEGIN; SET LOCAL ROLE m15_owner; EXPLAIN (COSTS OFF) $(page arr "$T4") ROLLBACK;" | grep -E 'Scan|Sort' | sed 's/^ *//; s/^-> *//' | head -4 | paste -sd'|' | sed 's/|/ | /g')"
echo "plan, zone, from the pairs, tag on 0.1 %, scope 1000: $(plan 1000 "$(from_pairs "$T4")")"
echo "plan, zone, walk, tag on 30 %, scope 1000: $(plan 1000 "$(walk "$T1")" "SET LOCAL enable_sort = off; SET LOCAL max_parallel_workers_per_gather = 0;")"
echo "plan, zone, walk without the two settings, tag on 30 %, scope 1000: $(plan 1000 "$(walk "$T1")")"
echo "rows the planner expects for the 0.1 % tag, every zone, as the owner (arr / json): $(run "BEGIN; SET LOCAL ROLE m15_owner; EXPLAIN SELECT 1 FROM m15.asset_arr WHERE tag_ids && ARRAY['$T4']::uuid[]; ROLLBACK;" | grep -o 'rows=[0-9]*' | head -1) / $(run "BEGIN; SET LOCAL ROLE m15_owner; EXPLAIN SELECT 1 FROM m15.asset_json WHERE tag_ids ?| ARRAY['$T4']; ROLLBACK;" | grep -o 'rows=[0-9]*' | head -1); it has $(run "SELECT count(*) FROM m15.asset_tag_join WHERE tag_id = '$T4';" | tail -1)"
echo "pairs: $(run "SELECT count(*) FROM m15.asset_tag_join;" | tail -1); sizes: $(run "SELECT string_agg(relname || ' ' || pg_size_pretty(pg_relation_size(c.oid)), ', ' ORDER BY relname) FROM pg_class c JOIN pg_namespace n ON n.oid = c.relnamespace WHERE n.nspname = 'm15' AND relname IN ('asset_tag_join', 'asset_tag_join_tag', 'asset_tag_join_asset', 'asset_tag_zone', 'asset_tag_zone_tag', 'asset_tag_zone_asset', 'asset_arr_tags', 'asset_json_tags');" | tail -1)"
fi

if part 5; then
echo "== 5. the fourth way, with the page written in two shapes and chosen by how many assets match"
for k in 4 3 2 1; do
  T=$(tag $k)
  head4 "tag $k ($(psqlm "-At -c \"SELECT string_agg(assets::text, ' / ' ORDER BY zones) FROM m15.scope_tag WHERE tag = $k\"") assets)"
  row "  how many, counted up to 2,001, from the pairs" "$(total zone "$T" 2001)"
  row "  how many, counted up to 10,001, from the pairs" "$(total zone "$T" 10001)"
  row "  page: start from at most 2,001 pairs, then sort" "$(from_pairs "$T")"
  row "  page: walk the assets by name, look each one up" "$(walk "$T")" "$WALK_SET"
  out=""
  for n in 1 20 100 1000; do
    m=$(psqlm "-At -c \"SELECT assets FROM m15.scope_tag WHERE tag = $k AND zones = $n\"")
    if [ "$m" -le 2000 ]; then mk "d15-cell" "$n" "$(total zone "$T" 2001)
$(from_pairs "$T")"; how=p; else mk "d15-cell" "$n" "$(total zone "$T" 2001)
$(walk "$T")" "$WALK_SET"; how=w; fi
    out="$out $(printf '%9s' "$(cell d15-cell)$how")"
  done
  printf '%-58s%s\n' "  count, then the shape that fits (p pairs, w walk)" "$out"
done
fi

if part 6; then
echo "== 6. writes, every zone in scope (what a background job has)"
# the identifiers arrive as one array, the way the application binds them; a new tag has no statistics yet, and a
# statement that joins the pairs to a list of assets can then be planned the wrong way round
ARR="ANY ((SELECT ids FROM m15.fifty WHERE b = :b)::uuid[])"
toggle() { # toggle <way> <columns of a new pair> <their values> <how the tags on the asset row change>
  echo "WITH gone AS (DELETE FROM m15.asset_tag_$1 t WHERE t.asset_id = $ARR AND t.tag_id = '$T41' RETURNING t.asset_id),
     added AS (INSERT INTO m15.asset_tag_$1 ($2) SELECT $3 FROM m15.asset_$1 a WHERE a.id = $ARR AND a.id NOT IN (SELECT asset_id FROM gone) RETURNING asset_id)
UPDATE m15.asset_$1 a SET version = a.version + 1$4 WHERE a.id = $ARR;"
}
PAIR="asset_id, tag_id, origin"; VAL="a.id, '$T41', 'rule'"
printf '%-58s %9s\n' "(ms per transaction)" "1,000"
one "  give or take one tag, 50 assets: join" "$(toggle join "$PAIR" "$VAL" "")"
one "  give or take one tag, 50 assets: arr" "$(toggle arr "$PAIR" "$VAL" ", tag_ids = CASE WHEN a.id IN (SELECT asset_id FROM gone) THEN array_remove(a.tag_ids, '$T41') ELSE a.tag_ids || '$T41'::uuid END")"
one "  give or take one tag, 50 assets: json" "$(toggle json "$PAIR" "$VAL" ", tag_ids = CASE WHEN a.id IN (SELECT asset_id FROM gone) THEN a.tag_ids - '$T41' ELSE a.tag_ids || to_jsonb('$T41'::text) END")"
one "  give or take one tag, 50 assets: zone" "$(toggle zone "asset_id, zone_id, tag_id, origin" "a.id, a.zone_id, '$T41', 'rule'" "")"
one "  change the criticality of 50 assets" "UPDATE m15.asset_join a SET criticality_rank = CASE a.criticality_rank WHEN 5 THEN 3 ELSE 5 END, version = a.version + 1 WHERE a.id = $ARR;"
one "  move 50 assets to another zone: join" "UPDATE m15.asset_join a SET zone_id = (SELECT id FROM m15.zone WHERE n = :z) WHERE a.id = $ARR;"
one "  move 50 assets to another zone: zone (pairs follow)" "UPDATE m15.asset_zone a SET zone_id = (SELECT id FROM m15.zone WHERE n = :z) WHERE a.id = $ARR;"
KEYSET="SELECT a.id, a.zone_id, a.name, a.asset_type, a.os_family, a.owner_unit, a.lifecycle, a.criticality_rank FROM m15.asset_zone a WHERE a.id > (SELECT after FROM m15.start WHERE b = :b) ORDER BY a.id LIMIT 1000;"
one "  a pass: the next 1,000 assets, the planner chooses" "$KEYSET"
mk "d15-cell" 1000 "$KEYSET" "$WALK_SET"; printf '%-58s %9s\n' "  a pass: the next 1,000 assets, walking the primary key" "$(cell d15-cell)"
one "  a pass: the pairs of 1,000 assets given as one array" "SELECT t.asset_id, t.tag_id, t.origin, t.rule_id FROM m15.asset_tag_zone t WHERE t.asset_id = ANY ((SELECT ids FROM m15.thousand WHERE b = :b)::uuid[]);"
fi
