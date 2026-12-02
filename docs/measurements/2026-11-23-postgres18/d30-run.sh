#!/usr/bin/env bash
# D30 (FEAT-0041): tags as a condition of mute rules and of assignment rules, on the data of D16 to D19 (run
# d19-run.sh first).
# Asked: a mute rule covers the findings of its zone and the zones under it; with a condition on tags it covers only
# those whose asset carries one of the tags. (1) What does it cost to find them, for the preview (counted up to
# 10,001) and for applying the rule (all of them), when the tag is on one asset, a few, some hundreds or some
# thousands of the assets under the rule, written three ways: J a join the planner orders as it likes, T from the tag
# (the assets that carry it, given as an array, then their findings), Z from the zone (its findings, one look at the
# tag for each); with the zones of the rule in scope, and with every zone in scope. (2) When assets get a tag that a
# rule in effect names, or lose it: their findings are looked at again against every rule in effect, matches are
# added or ended, dispositions written with an event each; for 1 and 100 assets in one go, and for 10,000 assets a
# hundred at a time. (3) What assignment rules need: the tags of the assets of one batch of findings, read in one
# statement through the view.
# One client; reads 3 s per cell after 1 s that is not counted. Part 3 writes, inside transactions that are rolled
# back after a CHECKPOINT, as the owner of the tables (as D19 did), and comes last; it prints how the large tables
# are reached before it runs a statement. The first run here, before the VACUUM (ANALYZE) at the end of part 3 had
# ever run on the table of findings, took 0.8 s for the look and 4 s for the dispositions of one asset; every run
# after it took milliseconds. Its output was not kept.
set -euo pipefail
cd "$(dirname "$0")"; . ./lib.sh; mkdir -p gen
part() { case " ${PARTS:-0 1 2 3 4} " in *" $1 "*) return 0 ;; *) return 1 ;; esac; }
one() { psqlm "-At -c \"$1\""; }
sql() { # stops the script when the statement fails, so that no line is printed for work that was not done
  local out; printf 'SET client_min_messages = warning;\n%s\n' "$1" > "$STAGE/run.sql"; chmod a+r "$STAGE/run.sql"
  out=$(psqlm "-At -f $STAGE/run.sql") || { echo "a statement failed: see the error above" >&2; exit 1; }
  printf '%s\n' "$out" | grep -v -e '^SET$' -e '^DO$' -e '^COMMIT$' -e '^BEGIN$' -e '^ROLLBACK$' -e '^CHECKPOINT$' -e '^$' || true
}
[ "${SKIP_SETUP:-0}" = 1 ] || psqlf d30-setup.sql >/dev/null 2>&1

RANK() { echo "CASE $1 WHEN 'critical' THEN 1 WHEN 'high' THEN 2 WHEN 'medium' THEN 3 ELSE 4 END"; }
KNOWN="NOT EXISTS (SELECT 1 FROM m16.weakness w WHERE w.id = c.subject_id AND w.known_exploited)"
# a rule of "high and below": open, not of the highest severity, the weakness not known to be exploited (FEAT-0031)
FITS="c.state = 'open' AND c.severity <> 'critical' AND $KNOWN"
ZONES() { one "SELECT '''{' || string_agg(zone_id::text, ',') || '}''::uuid[]' FROM m16.zone_under WHERE under_n = $1"; }
TAG() { one "SELECT '''{' || id || '}''::uuid[]' FROM m30.tag WHERE n = $1"; }
Z55=$(ZONES 55); Z5=$(ZONES 5)
scope() { # scope rule <zone n> | scope all
  if [ "$1" = rule ]; then echo "BEGIN; SET LOCAL ROLE m16_module; SELECT set_config('app.zones', (SELECT string_agg(zone_id::text, ',') FROM m16.zone_under WHERE under_n = $2), true) IS NOT NULL;"
  else echo "BEGIN; SET LOCAL ROLE m16_module; SELECT set_config('app.zones', (SELECT zones FROM m16.scope_set WHERE n = 1000), true) IS NOT NULL;"; fi
}
mk() { printf '%s\n%s\nCOMMIT;\n' "$(echo "$1" | sed 's/; /;\n/g')" "$2" > gen/d30-cell.sql; }
cell() { bench gen/d30-cell.sql 1 "${SECS:-3}" | sed 's/.* tps, //; s/ ms//'; }
ms() { mk "$1" "$2"; SECS=1 cell >/dev/null; cell; }
# the findings a rule over <zones> with <tags> covers, written three ways; <tail> is "LIMIT 10001" or empty
FOUND() { # FOUND <J|T|Z|none> <zones literal> <tags literal> <tail>
  case $1 in
    J) echo "SELECT count(*) FROM (SELECT c.id FROM m30.pub_asset_tag t JOIN m16.core_finding c ON c.asset_id = t.asset_id
          WHERE t.tag_id = ANY ($3) AND t.zone_id = ANY ($2) AND c.zone_id = ANY ($2) AND $FITS $4) x;" ;;
    T) echo "SELECT count(*) FROM (SELECT c.id FROM m16.core_finding c
          WHERE c.asset_id = ANY (ARRAY(SELECT t.asset_id FROM m30.pub_asset_tag t WHERE t.tag_id = ANY ($3) AND t.zone_id = ANY ($2)))
            AND c.zone_id = ANY ($2) AND $FITS $4) x;" ;;
    Z) echo "SELECT count(*) FROM (SELECT c.id FROM m16.core_finding c
          WHERE c.zone_id = ANY ($2) AND $FITS
            AND (SELECT 1 FROM m30.pub_asset_tag t WHERE t.asset_id = c.asset_id AND t.zone_id = ANY ($2) AND t.tag_id = ANY ($3) LIMIT 1) IS NOT NULL $4) x;" ;;
    none) echo "SELECT count(*) FROM (SELECT c.id FROM m16.core_finding c WHERE c.zone_id = ANY ($2) AND $FITS $4) x;" ;;
  esac
}

# As in D19: the disposition of some findings from the exceptions and the mute rules in effect that cover them,
# written only where it changed, with an event and a delivery for each of four subscribers.
DISPOSE() { # DISPOSE <sql giving finding_id, each once>
  echo "WITH f AS ($1),
    g AS (SELECT DISTINCT ON (v.finding_id) v.finding_id, r.id AS ref, r.rate_effect, r.score_effect, CASE WHEN r.score_effect = 'residual' THEN r.residual_risk END AS residual_risk
          FROM f JOIN m16.exception_coverage v ON v.finding_id = f.finding_id AND v.ended_at IS NULL
          JOIN m16.exception_request r ON r.id = v.request_id AND r.state = 'active'
          ORDER BY v.finding_id, CASE r.rate_effect WHEN 'excluded' THEN 1 WHEN 'compliant' THEN 2 ELSE 3 END, r.decided_at, r.n),
    m AS (SELECT DISTINCT ON (mm.finding_id) mm.finding_id, mm.mute_rule_id AS ref
          FROM f JOIN m16.mute_match mm ON mm.finding_id = f.finding_id AND mm.ended_at IS NULL
          JOIN m16.mute_rule mr ON mr.id = mm.mute_rule_id AND mr.state = 'active'
          ORDER BY mm.finding_id, mm.matched_at, mr.created_at, mr.n),
    want AS (SELECT f.finding_id, CASE WHEN g.finding_id IS NOT NULL THEN 'excepted' WHEN m.finding_id IS NOT NULL THEN 'muted' ELSE 'none' END AS disposition,
                    coalesce(g.ref, m.ref) AS ref, g.rate_effect, g.score_effect, g.residual_risk
             FROM f LEFT JOIN g ON g.finding_id = f.finding_id LEFT JOIN m ON m.finding_id = f.finding_id),
    u AS (UPDATE m16.core_finding c
          SET disposition = w.disposition, disposition_ref = w.ref, rate_effect = w.rate_effect, score_effect = w.score_effect, residual_risk = w.residual_risk,
              updated_at = now(), version = c.version + 1
          FROM want w
          WHERE c.id = w.finding_id
            AND (c.disposition, c.disposition_ref, c.rate_effect, c.score_effect, c.residual_risk) IS DISTINCT FROM (w.disposition, w.ref, w.rate_effect, w.score_effect, w.residual_risk)
          RETURNING c.id, c.zone_id, c.version, c.disposition, c.disposition_ref, c.rate_effect, c.score_effect),
    e AS (INSERT INTO m16.outbox (name, entity_kind, entity_id, entity_version, payload)
          SELECT 'smc.core.finding-disposition-changed', 'finding', id, version,
                 jsonb_build_object('kind', 'vulnerability', 'zoneId', zone_id, 'disposition', disposition, 'dispositionRef', disposition_ref, 'rateEffect', rate_effect, 'scoreEffect', score_effect)
          FROM u RETURNING id)
    INSERT INTO m16.outbox_delivery (event_id, subscriber) SELECT e.id, x.s FROM e CROSS JOIN (VALUES ('workflow'), ('compliance'), ('connectivity'), ('scoring')) x(s);"
}
# a rule with tags covers a finding when its asset carries one of them and sits under the zone of the rule
HAS_TAG="EXISTS (SELECT 1 FROM m30.rule_tag rt JOIN m30.asset_tag t ON t.tag_id = rt.tag_id AND t.asset_id = c.asset_id
                 JOIN m16.zone_under au ON au.zone_id = t.zone_id AND au.under_id = m.zone_id WHERE rt.mute_rule_id = m.id)"
# every rule in effect over the zone of each finding of some assets, for the findings it does not match yet
MATCH() { # MATCH <sql giving asset ids>
  echo "INSERT INTO m16.mute_match (mute_rule_id, finding_id, zone_id)
        SELECT m.id, c.id, c.zone_id
        FROM m16.core_finding c JOIN m16.zone_under u ON u.zone_id = c.zone_id JOIN m16.mute_rule m ON m.zone_id = u.under_id AND m.state = 'active'
        WHERE c.asset_id = ANY (ARRAY($1)) AND c.state = 'open' AND c.severity <> 'critical' AND $(RANK c.severity) >= m.max_severity_rank
          AND (m.subject_id IS NULL OR m.subject_id = c.subject_id) AND $KNOWN
          AND (NOT EXISTS (SELECT 1 FROM m30.rule_tag rt WHERE rt.mute_rule_id = m.id) OR $HAS_TAG)
        ON CONFLICT (mute_rule_id, finding_id) WHERE ended_at IS NULL DO NOTHING;"
}
# the matches of rules with tags that no longer hold for the findings of some assets
END_MATCH() { # END_MATCH <sql giving asset ids>
  echo "UPDATE m16.mute_match mm SET ended_at = now()
        FROM m16.core_finding c, m16.mute_rule m
        WHERE c.asset_id = ANY (ARRAY($1)) AND mm.finding_id = c.id AND mm.ended_at IS NULL AND m.id = mm.mute_rule_id
          AND EXISTS (SELECT 1 FROM m30.rule_tag rt WHERE rt.mute_rule_id = m.id) AND NOT $HAS_TAG;"
}
lsn() { echo "pg_current_wal_insert_lsn()"; }
T4="(SELECT id FROM m30.tag WHERE n = 4)"
# the rule: zone 5 and the 110 under it, high and below, assets that carry tag 4; applied before the clock starts
RULE="INSERT INTO m16.mute_rule (id, n, zone_id, max_severity_rank) VALUES ('00000000-0000-7000-8000-00000000d030', 9300, (SELECT id FROM m16.zone WHERE n = 5), 2);
      INSERT INTO m30.rule_tag VALUES ('00000000-0000-7000-8000-00000000d030', $T4);
      INSERT INTO m16.mute_match (mute_rule_id, finding_id, zone_id)
        SELECT '00000000-0000-7000-8000-00000000d030', c.id, c.zone_id FROM m16.core_finding c
        WHERE c.asset_id = ANY (ARRAY(SELECT t.asset_id FROM m30.asset_tag t WHERE t.tag_id = $T4 AND t.zone_id IN (SELECT zone_id FROM m16.zone_under WHERE under_n = 5)))
          AND c.zone_id IN (SELECT zone_id FROM m16.zone_under WHERE under_n = 5) AND $FITS;"
STAMP="round(extract(epoch FROM clock_timestamp() - t0) * 1000) || ' ms, ' || pg_size_pretty(pg_wal_lsn_diff($(lsn), l0)) || ' WAL'"

if part 0; then
echo "== 0. the data"
echo "tags: $(one "SELECT count(*) FROM m30.tag"); pairs of an asset and a tag: $(one "SELECT count(*) FROM m30.asset_tag"); assets with at least one: $(one "SELECT count(DISTINCT asset_id) FROM m30.asset_tag") of $(one "SELECT count(*) FROM m16.asset")"
echo "table $(one "SELECT pg_size_pretty(pg_table_size('m30.asset_tag'))"), indexes $(one "SELECT pg_size_pretty(pg_indexes_size('m30.asset_tag'))")"
echo "assets that carry tag 1, 2, 3, 4: $(one "SELECT string_agg(c::text, ', ' ORDER BY n) FROM (SELECT t.n, count(*) c FROM m30.asset_tag a JOIN m30.tag t ON t.id = a.tag_id WHERE t.n <= 4 GROUP BY t.n) x")"
for z in 55 5; do
  echo "under zone $z: $(one "SELECT count(*) FROM m16.zone_under WHERE under_n = $z") zones, $(one "SELECT count(*) FROM m16.asset WHERE zone_id IN (SELECT zone_id FROM m16.zone_under WHERE under_n = $z)") assets, $(one "SELECT count(*) FROM m16.core_finding c WHERE c.zone_id IN (SELECT zone_id FROM m16.zone_under WHERE under_n = $z) AND c.state = 'open'") open findings; assets there that carry tag 1, 2, 3, 4: $(one "SELECT string_agg(coalesce(x.c, 0)::text, ', ' ORDER BY g.n) FROM generate_series(1, 4) g(n) LEFT JOIN (SELECT t.n, count(*) c FROM m30.asset_tag a JOIN m30.tag t ON t.id = a.tag_id WHERE a.zone_id IN (SELECT zone_id FROM m16.zone_under WHERE under_n = $z) GROUP BY t.n) x ON x.n = g.n")"
done
echo "mute rules in effect (D19): $(one "SELECT count(*) FROM m16.mute_rule WHERE state = 'active'"); their matches not ended: $(one "SELECT count(*) FROM m16.mute_match WHERE ended_at IS NULL")"
fi

if part 1; then
echo
echo "== 1. the findings a rule with a tag covers (ms per transaction)"
for z in 55 5; do
  [ $z = 55 ] && ZL=$Z55 || ZL=$Z5
  for sc in rule all; do
    [ $sc = rule ] && S=$(scope rule $z) || S=$(scope all)
    echo "-- rule over zone $z and the zones under it, high and below; in scope: $([ $sc = rule ] && echo "the zones of the rule" || echo "every zone")"
    printf '%-34s %9s | %9s %9s %9s | %9s %9s %9s\n' "the tag" "covers" "J 10,001" "T 10,001" "Z 10,001" "J all" "T all" "Z all"
    printf '%-34s %9s | %9s %9s %9s | %9s %9s %9s\n' "no condition on tags" \
      "$(sql "$S $(FOUND none "$ZL" x "") COMMIT;" | tail -1)" "$(ms "$S" "$(FOUND none "$ZL" x "LIMIT 10001")")" "" "" "$(ms "$S" "$(FOUND none "$ZL" x "")")" "" ""
    for k in 1 2 3 4; do
      TL=$(TAG $k)
      printf '%-34s %9s | %9s %9s %9s | %9s %9s %9s\n' "tag $k" "$(sql "$S $(FOUND T "$ZL" "$TL" "") COMMIT;" | tail -1)" \
        "$(ms "$S" "$(FOUND J "$ZL" "$TL" "LIMIT 10001")")" "$(ms "$S" "$(FOUND T "$ZL" "$TL" "LIMIT 10001")")" "$(ms "$S" "$(FOUND Z "$ZL" "$TL" "LIMIT 10001")")" \
        "$(ms "$S" "$(FOUND J "$ZL" "$TL" "")")" "$(ms "$S" "$(FOUND T "$ZL" "$TL" "")")" "$(ms "$S" "$(FOUND Z "$ZL" "$TL" "")")"
    done
  done
done
fi

if part 2; then
echo
echo "== 2. the plans: rule over zone 5, every zone in scope, all the findings"
for k in 2 4; do
  TL=$(TAG $k)
  for w in J T Z; do
    out=$(sql "$(scope all) EXPLAIN (ANALYZE, BUFFERS, COSTS OFF, TIMING OFF) $(FOUND $w "$Z5" "$TL" "") ROLLBACK;" 2>&1)
    printf 'tag %s, %s: %s; execution %s ms; %s\n' "$k" "$w" \
      "$(echo "$out" | grep -v -e 'Cond:' -e 'Filter:' | grep -E 'Nested Loop|Hash Join|Merge Join|Index Scan|Index Only Scan|Seq Scan|Bitmap Heap Scan|Bitmap Index Scan' | sed 's/^ *//; s/^-> *//; s/ (actual.*//; s/ (never executed)//' | head -6 | paste -sd'|' | sed 's/|/ | /g')" \
      "$(echo "$out" | sed -n 's/^Execution Time: \([0-9.]*\) ms/\1/p')" \
      "$(echo "$out" | grep -m1 'Buffers:' | sed 's/^ *//')"
  done
done
fi

if part 4; then
echo
echo "== 4. what assignment rules read: the tags of the assets of a batch of findings, through the view"
ONEZ=$(one "SELECT zones FROM m16.scope_set WHERE n = 1")
A200=$(one "SELECT '''{' || string_agg(id::text, ',') || '}''::uuid[]' FROM (SELECT id FROM m16.asset WHERE zone_id = '$ONEZ' ORDER BY n LIMIT 200) x")
A1=$(one "SELECT '''{' || id || '}''::uuid[]' FROM m16.asset WHERE zone_id = '$ONEZ' ORDER BY n LIMIT 1")
echo "200 assets of one zone carry $(one "SELECT count(*) FROM m30.asset_tag WHERE asset_id = ANY ($A200)") tags between them"
printf '%-44s %9s %9s %9s %9s\n' "zones in scope (ms per transaction)" "1" "20" "100" "1,000"
for what in 200 1; do
  [ $what = 200 ] && AL=$A200 || AL=$A1
  out=""
  for n in 1 20 100 1000; do
    S="BEGIN; SET LOCAL ROLE m16_module; SELECT set_config('app.zones', (SELECT zones FROM m16.scope_set WHERE n = $n), true) IS NOT NULL;"
    out="$out $(printf '%9s' "$(ms "$S" "SELECT asset_id, tag_id FROM m30.pub_asset_tag WHERE asset_id = ANY ($AL);")")"
  done
  printf '%-44s%s\n' "the tags of $what asset(s), one statement" "$out"
done
fi

if part 3; then
echo
echo "== 3. assets get a tag that a rule in effect names, and lose it (every rule in effect looked at; rolled back)"
plan_of() { # plan_of <label of the assets> <statement>: how the large tables are reached, without running it
  sql "BEGIN;
$RULE
INSERT INTO m30.asset_tag (asset_id, zone_id, tag_id) SELECT asset_id, zone_id, $T4 FROM m30.pick_asset WHERE label = '$1';
EXPLAIN (COSTS OFF) $2
ROLLBACK;" | grep -E 'Scan' | grep -E ' on (core_finding|mute_match|exception_coverage|asset_tag)' | sed 's/^ *//; s/^-> *//; s/ c_1$/ c/; s/ t_1$/ t/' | sort | uniq -c | sed 's/^ *//' | paste -sd';' | sed 's/;/; /g'
}
change() { # change <label of the assets>
  local n=$1 P="SELECT asset_id FROM m30.pick_asset WHERE label = '$1'" out
  local F="SELECT c.id AS finding_id FROM m16.core_finding c WHERE c.asset_id = ANY (ARRAY($P)) AND c.state = 'open'"
  echo "-- $n asset(s) under zone 5 get tag 4"
  echo "   plan, the look: $(plan_of "$n" "$(MATCH "$P")")"
  echo "   plan, the dispositions: $(plan_of "$n" "$(DISPOSE "$F")")"
  sql "CHECKPOINT;" >/dev/null
  out=$(sql "BEGIN;
$RULE
CREATE TEMP TABLE got ON COMMIT DROP AS SELECT 0::bigint AS matches0, 0::bigint AS events0;
UPDATE got SET matches0 = (SELECT count(*) FROM m16.mute_match WHERE mute_rule_id = '00000000-0000-7000-8000-00000000d030'), events0 = (SELECT count(*) FROM m16.outbox);
INSERT INTO m30.asset_tag (asset_id, zone_id, tag_id) SELECT asset_id, zone_id, $T4 FROM m30.pick_asset WHERE label = '$n';
CREATE TEMP TABLE w ON COMMIT DROP AS SELECT $(lsn) AS l0, clock_timestamp() AS t0;
$(MATCH "$P")
SELECT 'looked at and matched: ' || $STAMP FROM w;
$(DISPOSE "$F")
SELECT 'with the dispositions and the events: ' || $STAMP FROM w;
SELECT 'open findings of these assets: ' || (SELECT count(*) FROM m16.core_finding c WHERE c.asset_id = ANY (ARRAY($P)) AND c.state = 'open')
    || '; matches added: ' || (SELECT count(*) FROM m16.mute_match WHERE mute_rule_id = '00000000-0000-7000-8000-00000000d030') - matches0
    || '; findings written, an event each: ' || (SELECT count(*) FROM m16.outbox) - events0 FROM got;
UPDATE got SET events0 = (SELECT count(*) FROM m16.outbox);
DELETE FROM m30.asset_tag WHERE tag_id = $T4 AND asset_id IN ($P);
DROP TABLE w; CREATE TEMP TABLE w ON COMMIT DROP AS SELECT $(lsn) AS l0, clock_timestamp() AS t0;
$(END_MATCH "$P")
SELECT 'the tag taken off again, matches ended: ' || $STAMP FROM w;
$(DISPOSE "$F")
SELECT 'with the dispositions and the events: ' || $STAMP FROM w;
SELECT 'matches ended: ' || (SELECT count(*) FROM m16.mute_match WHERE mute_rule_id = '00000000-0000-7000-8000-00000000d030' AND ended_at IS NOT NULL)
    || '; findings written, an event each: ' || (SELECT count(*) FROM m16.outbox) - events0 FROM got;
ROLLBACK;")
  printf '%s\n' "$out" | sed 's/^/   /'
}
for n in 1 100; do change $n; done
# Ten thousand assets, a hundred at a time (a subscriber is handed events in batches): the findings of each batch read
# once before the clock of the look starts, so that reading them is counted apart. Whether that read comes from the
# disk depends on what ran before: in one statement for all 10,000 assets, with the pages not in memory, the look alone
# took 19 s here (83,000 pages read, the bitmap gone lossy); that output was not kept either.
BATCH="SELECT unnest(v_ids)"
BF="SELECT c.id AS finding_id FROM m16.core_finding c WHERE c.asset_id = ANY (v_ids) AND c.state = 'open'"
LOOP() { # LOOP <label of the first step> <first statement> <label of the second step> <second statement> [read first]
  echo "DO \$\$ DECLARE v_b int; v_ids uuid[]; v_t timestamptz; v_cold numeric := 0; v_one numeric := 0; v_two numeric := 0; BEGIN
    $([ -n "${5:-}" ] && echo "FOR v_b IN 0..99 LOOP
      v_ids := ARRAY(SELECT asset_id FROM m30.pick_asset WHERE label = '10000' AND batch = v_b);
      v_t := clock_timestamp();
      PERFORM count(*) FROM m16.core_finding c WHERE c.asset_id = ANY (v_ids) AND c.state = 'open';
      v_cold := v_cold + extract(epoch FROM clock_timestamp() - v_t) * 1000;
    END LOOP;
    INSERT INTO res VALUES ('the findings of these assets read once before the clock starts', v_cold);")
    FOR v_b IN 0..99 LOOP
      v_ids := ARRAY(SELECT asset_id FROM m30.pick_asset WHERE label = '10000' AND batch = v_b);
      v_t := clock_timestamp();
      $2
      v_one := v_one + extract(epoch FROM clock_timestamp() - v_t) * 1000; v_t := clock_timestamp();
      $4
      v_two := v_two + extract(epoch FROM clock_timestamp() - v_t) * 1000;
    END LOOP;
    INSERT INTO res VALUES ('$1', v_one), ('$3', v_two);
  END \$\$;"
}
sql "CHECKPOINT;" >/dev/null
P="SELECT asset_id FROM m30.pick_asset WHERE label = '10000'"
out=$(sql "BEGIN;
$RULE
CREATE TEMP TABLE got ON COMMIT DROP AS SELECT 0::bigint AS matches0, 0::bigint AS events0;
UPDATE got SET matches0 = (SELECT count(*) FROM m16.mute_match WHERE mute_rule_id = '00000000-0000-7000-8000-00000000d030'), events0 = (SELECT count(*) FROM m16.outbox);
INSERT INTO m30.asset_tag (asset_id, zone_id, tag_id) SELECT asset_id, zone_id, $T4 FROM m30.pick_asset WHERE label = '10000';
CREATE TEMP TABLE res (what text, ms numeric) ON COMMIT DROP;
CREATE TEMP TABLE w ON COMMIT DROP AS SELECT $(lsn) AS l0, clock_timestamp() AS t0;
$(LOOP "looked at and matched" "$(MATCH "$BATCH")" "the dispositions and the events" "$(DISPOSE "$BF")" first)
SELECT what || ': ' || round(ms) || ' ms' FROM res;
SELECT 'WAL: ' || pg_size_pretty(pg_wal_lsn_diff($(lsn), l0)) FROM w;
SELECT 'open findings of these assets: ' || (SELECT count(*) FROM m16.core_finding c WHERE c.asset_id = ANY (ARRAY($P)) AND c.state = 'open')
    || '; matches added: ' || (SELECT count(*) FROM m16.mute_match WHERE mute_rule_id = '00000000-0000-7000-8000-00000000d030') - matches0
    || '; findings written, an event each: ' || (SELECT count(*) FROM m16.outbox) - events0 FROM got;
UPDATE got SET events0 = (SELECT count(*) FROM m16.outbox);
DELETE FROM m30.asset_tag WHERE tag_id = $T4 AND asset_id IN ($P);
TRUNCATE res; DROP TABLE w; CREATE TEMP TABLE w ON COMMIT DROP AS SELECT $(lsn) AS l0, clock_timestamp() AS t0;
$(LOOP "the tag taken off again, matches ended" "$(END_MATCH "$BATCH")" "the dispositions and the events" "$(DISPOSE "$BF")")
SELECT what || ': ' || round(ms) || ' ms' FROM res;
SELECT 'WAL: ' || pg_size_pretty(pg_wal_lsn_diff($(lsn), l0)) FROM w;
SELECT 'matches ended: ' || (SELECT count(*) FROM m16.mute_match WHERE mute_rule_id = '00000000-0000-7000-8000-00000000d030' AND ended_at IS NOT NULL)
    || '; findings written, an event each: ' || (SELECT count(*) FROM m16.outbox) - events0 FROM got;
ROLLBACK;")
echo "-- 10000 assets under zone 5 get tag 4, a hundred at a time"
printf '%s\n' "$out" | sed 's/^/   /'
echo "nothing is left: rules $(one "SELECT count(*) FROM m16.mute_rule"), pairs $(one "SELECT count(*) FROM m30.asset_tag"), events $(one "SELECT count(*) FROM m16.outbox")"
sql "VACUUM (ANALYZE) m16.core_finding; VACUUM m16.mute_match; VACUUM m16.outbox; VACUUM m16.outbox_delivery;" >/dev/null
fi
