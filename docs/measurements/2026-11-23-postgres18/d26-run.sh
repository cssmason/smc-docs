#!/usr/bin/env bash
# D26 (FEAT-0037): a zone moved under another parent (run d19-run.sh first; D20 to D25 leave what this reads as it was).
# Asked: (1) what the tree costs to work out from the parents; (2) how long the numbers shown before a move take: who
# loses and who gains sight of the zone, which exceptions and mute rules stop or start reaching it and how many
# findings that touches, for a move of one zone, of a zone with ten under it and of a top with 110 under it;
# (3) what looking at the findings of the moved zones again costs after the move, and what it writes; (4) the other
# way of doing (3): every exception and every mute rule in effect looked at whole, whatever moved.
# Reads: one client, 3 seconds a cell, as the role of a module that sees every zone. Each move is made and followed
# inside a transaction that is rolled back, so the tables are left as they were; each such line ran once.
# PARTS="1" runs only that part; MOVES="1 2" follows only those moves in part 3; SKIP_SETUP=1 keeps the tables of the
# last run.
set -euo pipefail
cd "$(dirname "$0")"; . ./lib.sh; mkdir -p gen
part() { case " ${PARTS:-0 1 2 3 4} " in *" $1 "*) return 0 ;; *) return 1 ;; esac; }
one() { psqlm "-At -c \"$1\""; }
sql() { # stops the script when the statement fails, so that no line is printed for work that was not done
  local out; printf 'SET client_min_messages = warning;\n%s\n' "$1" > "$STAGE/run.sql"; chmod a+r "$STAGE/run.sql"
  out=$(psqlm "-At -f $STAGE/run.sql") || { echo "a statement failed: see the error above" >&2; exit 1; }
  printf '%s\n' "$out" | grep -v -e '^SET$' -e '^DO$' -e '^COMMIT$' -e '^BEGIN$' -e '^ROLLBACK$' -e '^$' || true
}
once() { # once <label> <sql>: one run of a statement that only reads, wall time, and what it answered
  local t0 t1 out; t0=$(date +%s.%N); out=$(sql "$2" | tail -1); t1=$(date +%s.%N)
  printf '%-92s %8.0f ms  %s\n' "$1" "$(echo "($t1 - $t0) * 1000" | bc -l)" "$out"
}
mkcell() { { printf 'BEGIN;\nSET LOCAL ROLE m16_module;\n'
             printf "SELECT set_config('app.zones', (SELECT zones FROM m16.scope_set WHERE n = 1000), true);\n"
             printf '%s;\nCOMMIT;\n' "$1"; } > gen/d26-cell.sql; }
cell() { bench gen/d26-cell.sql 1 "${SECS:-3}" | sed 's/.* tps, //; s/ ms//'; }
row3() { # row3 <label> <function that prints the statement of move $1>: ms per transaction for the three moves
  local out="" i; for i in 0 1 2; do mkcell "$($2 $i)"; out="$out $(printf '%10s' "$(cell)")"; done; printf '%-84s%s\n' "$1" "$out"; }
fact3() { # the value the statement of each move answers
  local out="" i; for i in 0 1 2; do out="$out $(printf '%10s' "$(one "$($2 $i)")")"; done; printf '%-84s%s\n' "$1" "$out"; }
head3() { printf '%-84s %10s %10s %10s\n' "$1" "one zone" "eleven" "111"; }
[ "${SKIP_SETUP:-0}" = 1 ] || psqlf d26-setup.sql >/dev/null
# D19 ends with one weakness taken off the list of the known exploited while the matches of its findings stay ended:
# as the tables stand, the mute rules would match those findings again. For the length of this script it is put back
# on the list, so that the matches in place are what the rules in effect give; the last line of the script undoes it.
KW=$(one "SELECT c.subject_id FROM m16.mute_match mm JOIN m16.core_finding c ON c.id = mm.finding_id WHERE mm.ended_at IS NOT NULL GROUP BY 1 ORDER BY count(*) DESC, 1 LIMIT 1")
if [ -n "$KW" ]; then
  sql "UPDATE m16.weakness SET known_exploited = true WHERE id = '$KW' AND NOT known_exploited;" >/dev/null
  trap 'sql "UPDATE m16.weakness SET known_exploited = false WHERE id = '"'"'$KW'"'"' AND known_exploited_on IS NULL;" >/dev/null' EXIT
fi

RANK() { echo "CASE $1 WHEN 'critical' THEN 1 WHEN 'high' THEN 2 WHEN 'medium' THEN 3 ELSE 4 END"; }
KNOWN="NOT EXISTS (SELECT 1 FROM m16.weakness w WHERE w.id = c.subject_id AND w.known_exploited)"

# -- the tree, from the parent of each zone as core keeps it
SUB() { echo "WITH RECURSIVE t AS (SELECT id, n FROM m16.zone_parent WHERE n = $1 UNION ALL SELECT c.id, c.n FROM m16.zone_parent c JOIN t ON c.parent_id = t.id) SELECT id, n FROM t"; }
LINE() { echo "WITH RECURSIVE a AS (SELECT id, n, parent_id FROM m16.zone_parent WHERE n = $1 UNION ALL SELECT p.id, p.n, p.parent_id FROM m16.zone_parent p JOIN a ON p.id = a.parent_id) SELECT id, n FROM a"; }
UNDER_ALL="WITH RECURSIVE u AS (SELECT id AS zone_id, id AS under_id, parent_id FROM m16.zone_parent UNION ALL SELECT u.zone_id, p.id, p.parent_id FROM u JOIN m16.zone_parent p ON p.id = u.parent_id) SELECT count(*) FROM u"
arr() { one "SELECT coalesce(array_agg(id ORDER BY n), '{}')::text FROM ($1) q"; }

# -- a move: the zone, the zones under it (T), the line above it before (O) and after (N), the zones that stop being
# above it (L) and those that start (G)
declare -a ZS ZP SN PN T O N L G
plan() { # plan <index> <zone n> <new parent n>
  local i=$1 s=$2 p=$3 f
  f=$(one "SELECT coalesce((SELECT p.n FROM m16.zone_parent z JOIN m16.zone_parent p ON p.id = z.parent_id WHERE z.n = $s), -1)")
  SN[$i]=$s; PN[$i]=$p
  ZS[$i]=$(one "SELECT id FROM m16.zone_parent WHERE n = $s"); ZP[$i]=$(one "SELECT id FROM m16.zone_parent WHERE n = $p")
  T[$i]=$(arr "$(SUB "$s")")
  if [ "$f" -ge 0 ]; then O[$i]=$(arr "$(LINE "$f")"); else O[$i]='{}'; fi
  N[$i]=$(arr "$(LINE "$p")")
  L[$i]=$(one "SELECT coalesce(array_agg(x), '{}')::text FROM unnest('${O[$i]}'::uuid[]) x WHERE x <> ALL ('${N[$i]}'::uuid[])")
  G[$i]=$(one "SELECT coalesce(array_agg(x), '{}')::text FROM unnest('${N[$i]}'::uuid[]) x WHERE x <> ALL ('${O[$i]}'::uuid[])")
}
Tq() { echo "'${T[$1]}'::uuid[]"; }; Lq() { echo "'${L[$1]}'::uuid[]"; }; Gq() { echo "'${G[$1]}'::uuid[]"; }
Oq() { echo "'${O[$1]}'::uuid[]"; }; Nq() { echo "'${N[$1]}'::uuid[]"; }
# 0: zone 421 from under 42 to under 48, the same top. 1: zone 13 with its ten from under top 1 to under top 0.
# 2: top 1 with the 110 under it to under zone 48 of another top (nothing stops being above it; 48 carries two mute
# rules about every finding of low severity, so this is also the move that makes the most matches).
plan 0 421 48; plan 1 13 0; plan 2 1 48
p_zones() { echo "SELECT cardinality($(Tq "$1"))"; }; p_nl() { echo "SELECT cardinality($(Lq "$1"))"; }; p_ng() { echo "SELECT cardinality($(Gq "$1"))"; }

# -- the numbers shown before a move
p_assets() { echo "SELECT count(*) FROM m16.asset WHERE zone_id = ANY ($(Tq "$1"))"; }
p_findings() { echo "SELECT count(*) FROM m16.core_finding WHERE zone_id = ANY ($(Tq "$1")) AND state = 'open'"; }
p_lose() { echo "SELECT count(*) FROM (SELECT subject_ref FROM m16.scope_grant WHERE zone_id = ANY ($(Lq "$1")) EXCEPT SELECT subject_ref FROM m16.scope_grant WHERE zone_id = ANY ($(Nq "$1")) OR zone_id = '${ZS[$1]}') x"; }
p_gain() { echo "SELECT count(*) FROM (SELECT subject_ref FROM m16.scope_grant WHERE zone_id = ANY ($(Gq "$1")) EXCEPT SELECT subject_ref FROM m16.scope_grant WHERE zone_id = ANY ($(Oq "$1")) OR zone_id = '${ZS[$1]}') x"; }
EX_AT() { echo "SELECT count(*) FROM m16.exception_request r WHERE r.state = 'active' AND r.scope_kind = 'zone' AND r.scope_zone_id = ANY ($1)"; }
p_ex_l() { EX_AT "$(Lq "$1")"; }; p_ex_g() { EX_AT "$(Gq "$1")"; }
EX_END() { # the coverage that would end: <index> <limit>
  echo "SELECT count(*) FROM (SELECT 1 FROM m16.exception_request r JOIN m16.exception_coverage v ON v.request_id = r.id AND v.ended_at IS NULL
        WHERE r.state = 'active' AND r.scope_kind = 'zone' AND r.scope_zone_id = ANY ($(Lq "$1")) AND v.zone_id = ANY ($(Tq "$1")) $2) x"; }
EX_NEW() { # the findings of the moved zones that the exceptions of the gained zones would cover: <index> <limit>
  echo "SELECT count(*) FROM (SELECT 1 FROM m16.exception_request r
        JOIN m16.core_finding c ON c.subject_kind = r.subject_kind AND c.subject_id = r.subject_id AND c.state = 'open' AND c.zone_id = ANY ($(Tq "$1"))
        WHERE r.state = 'active' AND r.scope_kind = 'zone' AND r.scope_zone_id = ANY ($(Gq "$1")) $2) x"; }
p_ex_end() { EX_END "$1" "LIMIT 10001"; }; p_ex_new() { EX_NEW "$1" "LIMIT 10001"; }
MR_AT() { echo "SELECT count(*) FROM m16.mute_rule m WHERE m.state = 'active' AND m.zone_id = ANY ($1)"; }
p_mr_l() { MR_AT "$(Lq "$1")"; }; p_mr_g() { MR_AT "$(Gq "$1")"; }
MM_END() { echo "SELECT count(*) FROM (SELECT 1 FROM m16.mute_rule m JOIN m16.mute_match mm ON mm.mute_rule_id = m.id AND mm.ended_at IS NULL
        WHERE m.state = 'active' AND m.zone_id = ANY ($(Lq "$1")) AND mm.zone_id = ANY ($(Tq "$1")) $2) x"; }
# a rule about one weakness is found from the weakness, a rule about every finding from the zones
MM_NEW() { echo "SELECT count(*) FROM (
        (SELECT 1 FROM m16.mute_rule m JOIN m16.core_finding c ON c.subject_kind = 'weakness' AND c.subject_id = m.subject_id
         WHERE m.state = 'active' AND m.zone_id = ANY ($(Gq "$1")) AND m.subject_id IS NOT NULL AND c.zone_id = ANY ($(Tq "$1")) AND c.state = 'open'
           AND c.severity <> 'critical' AND $(RANK c.severity) >= m.max_severity_rank AND $KNOWN)
        UNION ALL
        (SELECT 1 FROM m16.mute_rule m JOIN m16.core_finding c ON c.zone_id = ANY ($(Tq "$1")) AND c.state = 'open'
         WHERE m.state = 'active' AND m.zone_id = ANY ($(Gq "$1")) AND m.subject_id IS NULL
           AND c.severity <> 'critical' AND $(RANK c.severity) >= m.max_severity_rank AND $KNOWN)
        $2) x"; }
p_mm_end() { MM_END "$1" "LIMIT 10001"; }; p_mm_new() { MM_NEW "$1" "LIMIT 10001"; }
u_ex_end() { EX_END "$1" ""; }; u_ex_new() { EX_NEW "$1" ""; }; u_mm_end() { MM_END "$1" ""; }; u_mm_new() { MM_NEW "$1" ""; }
p_scope() { echo "$(p_lose "$1"); $(p_gain "$1")"; }
p_ex_lose() { echo "$(p_ex_l "$1"); $(p_ex_end "$1")"; }; p_ex_gain() { echo "$(p_ex_g "$1"); $(p_ex_new "$1")"; }
p_mr_lose() { echo "$(p_mr_l "$1"); $(p_mm_end "$1")"; }; p_mr_gain() { echo "$(p_mr_g "$1"); $(p_mm_new "$1")"; }
p_all() { echo "$(p_assets "$1"); $(p_lose "$1"); $(p_gain "$1"); $(p_ex_l "$1"); $(p_ex_g "$1"); $(p_ex_end "$1"); $(p_ex_new "$1"); $(p_mr_l "$1"); $(p_mr_g "$1"); $(p_mm_end "$1"); $(p_mm_new "$1")"; }

# -- after a move: the findings of the moved zones looked at again (the exceptions and the mute rules as in D19)
END_COVER="UPDATE m16.exception_coverage v SET ended_at = now() FROM m16.exception_request r
        WHERE v.finding_id = ANY (picked) AND v.ended_at IS NULL AND r.id = v.request_id AND r.scope_kind = 'zone'
          AND NOT EXISTS (SELECT 1 FROM m16.zone_under u WHERE u.zone_id = v.zone_id AND u.under_id = r.scope_zone_id)
        RETURNING v.finding_id"
COVER="INSERT INTO m16.exception_coverage (request_id, finding_id, zone_id, is_after_approval)
        SELECT r.id, c.id, c.zone_id, true
        FROM m16.core_finding c JOIN m16.exception_request r ON r.subject_kind = c.subject_kind AND r.subject_id = c.subject_id AND r.state = 'active'
        WHERE c.id = ANY (picked) AND c.state = 'open'
          AND (r.scope_kind = 'weakness'
            OR (r.scope_kind = 'zone' AND EXISTS (SELECT 1 FROM m16.zone_under u WHERE u.zone_id = c.zone_id AND u.under_id = r.scope_zone_id))
            OR (r.scope_kind = 'asset' AND EXISTS (SELECT 1 FROM m16.exception_scope_asset sa WHERE sa.request_id = r.id AND sa.asset_id = c.asset_id)))
        ON CONFLICT (request_id, finding_id) WHERE ended_at IS NULL DO NOTHING
        RETURNING finding_id"
END_MATCH="UPDATE m16.mute_match mm SET ended_at = now() FROM m16.mute_rule m
        WHERE mm.finding_id = ANY (picked) AND mm.ended_at IS NULL AND m.id = mm.mute_rule_id
          AND NOT EXISTS (SELECT 1 FROM m16.zone_under u WHERE u.zone_id = mm.zone_id AND u.under_id = m.zone_id)
        RETURNING mm.finding_id"
MATCH="INSERT INTO m16.mute_match (mute_rule_id, finding_id, zone_id)
        SELECT m.id, c.id, c.zone_id
        FROM m16.core_finding c JOIN m16.zone_under u ON u.zone_id = c.zone_id JOIN m16.mute_rule m ON m.zone_id = u.under_id AND m.state = 'active'
        WHERE c.id = ANY (picked) AND c.state = 'open' AND c.severity <> 'critical' AND $(RANK c.severity) >= m.max_severity_rank
          AND (m.subject_id IS NULL OR m.subject_id = c.subject_id) AND $KNOWN
        ON CONFLICT (mute_rule_id, finding_id) WHERE ended_at IS NULL DO NOTHING
        RETURNING finding_id"
# The disposition of some findings, as in D19: under an exception the one with the strongest effect, then the one
# decided first; else muted by the rule that matched first; else none. A finding is written, with an event and a
# delivery for each of four subscribers, only where one of the five values changed.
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
# The open findings of the given zones, a zone at a time, 5,000 a turn. Each turn: coverage that no longer holds is
# ended, coverage that now holds is added, the same for the matches of mute rules, then the disposition is worked
# out again: of every finding looked at (all), or only of those whose coverage or matches changed (changed).
SWEEP() { # SWEEP <array of zones> <all|changed>
  local dispose
  if [ "$2" = all ]; then dispose=$(DISPOSE "SELECT unnest(picked) AS finding_id"); else dispose=$(DISPOSE "SELECT DISTINCT x AS finding_id FROM unnest(touched) x"); fi
  echo "DO \$\$
    DECLARE zone_one uuid; picked uuid[]; got uuid[]; touched uuid[]; last_id uuid;
            n_seen bigint := 0; n_turns bigint := 0; n_cov_end bigint := 0; n_cov_add bigint := 0; n_mm_end bigint := 0; n_mm_add bigint := 0;
    BEGIN
      FOREACH zone_one IN ARRAY $1 LOOP
        last_id := NULL;
        LOOP
          SELECT array_agg(id ORDER BY id) INTO picked FROM (SELECT id FROM m16.core_finding WHERE zone_id = zone_one AND state = 'open' AND (last_id IS NULL OR id > last_id) ORDER BY id LIMIT 5000) q;
          EXIT WHEN picked IS NULL;
          last_id := picked[array_upper(picked, 1)]; n_seen := n_seen + cardinality(picked); n_turns := n_turns + 1;
          WITH w AS ($END_COVER) SELECT coalesce(array_agg(finding_id), '{}') INTO touched FROM w; n_cov_end := n_cov_end + cardinality(touched);
          WITH w AS ($COVER) SELECT coalesce(array_agg(finding_id), '{}') INTO got FROM w; n_cov_add := n_cov_add + cardinality(got); touched := touched || got;
          WITH w AS ($END_MATCH) SELECT coalesce(array_agg(finding_id), '{}') INTO got FROM w; n_mm_end := n_mm_end + cardinality(got); touched := touched || got;
          WITH w AS ($MATCH) SELECT coalesce(array_agg(finding_id), '{}') INTO got FROM w; n_mm_add := n_mm_add + cardinality(got); touched := touched || got;
          $dispose
        END LOOP;
      END LOOP;
      INSERT INTO d26_out VALUES (1, 'findings looked at', n_seen), (2, 'turns', n_turns), (3, 'coverage ended', n_cov_end), (4, 'coverage added', n_cov_add),
                                 (5, 'matches ended', n_mm_end), (6, 'matches added', n_mm_add);
    END \$\$;"
}
# -- the other way: every exception whose scope is a zone and every mute rule in effect, what each should cover
# against what it covers
EX_WHOLE="WITH want AS (SELECT r.id AS request_id, c.id AS finding_id FROM m16.exception_request r JOIN m16.zone_under u ON u.under_id = r.scope_zone_id
                      JOIN m16.core_finding c ON c.subject_kind = r.subject_kind AND c.subject_id = r.subject_id AND c.zone_id = u.zone_id AND c.state = 'open'
                      WHERE r.state = 'active' AND r.scope_kind = 'zone'),
       have AS (SELECT v.request_id, v.finding_id FROM m16.exception_coverage v JOIN m16.exception_request r ON r.id = v.request_id AND r.state = 'active' AND r.scope_kind = 'zone'
                JOIN m16.core_finding c ON c.id = v.finding_id AND c.state = 'open' WHERE v.ended_at IS NULL)
  SELECT 'to add ' || (SELECT count(*) FROM (SELECT * FROM want EXCEPT SELECT * FROM have) a) || ', to end ' || (SELECT count(*) FROM (SELECT * FROM have EXCEPT SELECT * FROM want) e) || ', of ' || (SELECT count(*) FROM have) || ' in place'"
MR_WHOLE="WITH want AS (
         (SELECT m.id AS mute_rule_id, c.id AS finding_id FROM m16.mute_rule m JOIN m16.zone_under u ON u.under_id = m.zone_id
          JOIN m16.core_finding c ON c.subject_kind = 'weakness' AND c.subject_id = m.subject_id AND c.zone_id = u.zone_id
          WHERE m.state = 'active' AND m.subject_id IS NOT NULL AND c.state = 'open' AND c.severity <> 'critical' AND $(RANK c.severity) >= m.max_severity_rank AND $KNOWN)
         UNION ALL
         (SELECT m.id, c.id FROM m16.mute_rule m JOIN m16.zone_under u ON u.under_id = m.zone_id JOIN m16.core_finding c ON c.zone_id = u.zone_id AND c.state = 'open'
          WHERE m.state = 'active' AND m.subject_id IS NULL AND c.severity <> 'critical' AND $(RANK c.severity) >= m.max_severity_rank AND $KNOWN)),
       have AS (SELECT mm.mute_rule_id, mm.finding_id FROM m16.mute_match mm JOIN m16.mute_rule m ON m.id = mm.mute_rule_id AND m.state = 'active'
                JOIN m16.core_finding c ON c.id = mm.finding_id AND c.state = 'open' WHERE mm.ended_at IS NULL)
  SELECT 'to add ' || (SELECT count(*) FROM (SELECT * FROM want EXCEPT SELECT * FROM have) a) || ', to end ' || (SELECT count(*) FROM (SELECT * FROM have EXCEPT SELECT * FROM want) e) || ', of ' || (SELECT count(*) FROM have) || ' in place'"

# One move made, followed and rolled back. Prints a line for each step: wall time inside the server, WAL, and what
# was written. WAL is counted from the insert position, so that what a transaction wrote shows before it ends.
MOVE_SQL() { # MOVE_SQL <index>: the tree after the move (the parent, and the rows of "lies under" of the moved zones)
  echo "UPDATE m16.zone_parent SET parent_id = '${ZP[$1]}' WHERE id = '${ZS[$1]}';
        DELETE FROM m16.zone_under u WHERE u.zone_id = ANY ($(Tq "$1")) AND u.under_id = ANY ($(Lq "$1"));
        INSERT INTO m16.zone_under (zone_id, under_id, zone_n, under_n) SELECT t.id, g.id, t.n, g.n FROM m16.zone t, m16.zone g WHERE t.id = ANY ($(Tq "$1")) AND g.id = ANY ($(Gq "$1"));"
}
BACK_SQL() { # the top of move 2 back at the top
  echo "UPDATE m16.zone_parent SET parent_id = NULL WHERE id = '${ZS[$1]}';
        DELETE FROM m16.zone_under u WHERE u.zone_id = ANY ($(Tq "$1")) AND u.under_id = ANY ($(Gq "$1"));"
}
STEP_START="SELECT clock_timestamp() AS t0, pg_current_wal_insert_lsn() AS l0 \\gset"
STEP_END() { echo "SELECT rpad('$1', 92) || lpad(round(extract(epoch FROM clock_timestamp() - :'t0'::timestamptz) * 1000)::text, 9) || ' ms' || lpad(pg_size_pretty(pg_wal_lsn_diff(pg_current_wal_insert_lsn(), :'l0'::pg_lsn)), 11) || ' WAL';"; }
OUT="SELECT '     ' || string_agg(k || ' ' || v, '; ' ORDER BY ord) FROM d26_out; SELECT '     findings written, an event each: ' || count(*) FROM m16.outbox; TRUNCATE d26_out;"
DISPOSED() { echo "SELECT '     the open findings of the moved zones $1: ' || string_agg(disposition || ' ' || c, ', ' ORDER BY disposition) FROM (SELECT disposition, count(*) c FROM m16.core_finding WHERE zone_id = ANY ($(Tq "$2")) AND state = 'open' GROUP BY 1) t;"; }
followed() { # followed <index> <all|changed> [whole] [back]
  { printf 'SET client_min_messages = warning;\n'
    # the rows the steps will touch are read once first, so that no step pays for a cold cache
    printf '%s\n' "SELECT count(c.severity), count(mm.matched_at), count(v.covered_at) FROM m16.core_finding c LEFT JOIN m16.mute_match mm ON mm.finding_id = c.id AND mm.ended_at IS NULL LEFT JOIN m16.exception_coverage v ON v.finding_id = c.id AND v.ended_at IS NULL WHERE c.zone_id = ANY ($(Tq "$1")) AND c.state = 'open' \\gset warm_"
    printf 'CHECKPOINT;\nBEGIN;\nCREATE TEMP TABLE d26_out (ord int, k text, v bigint) ON COMMIT DROP;\n'
    printf '%s\n' "$(DISPOSED before "$1")"
    printf '%s\n%s\n%s\n' "$STEP_START" "$(MOVE_SQL "$1")" "$(STEP_END "  the move: the parent, and which zones the moved ones lie under")"
    if [ "${3:-}" = whole ]; then
      printf '%s\n' "$STEP_START" "SELECT '     every exception whose scope is a zone, whole: ' || ($EX_WHOLE);" "$(STEP_END "  the other way, exceptions: what each should cover against what it covers")"
      printf '%s\n' "$STEP_START" "SELECT '     every mute rule, whole: ' || ($MR_WHOLE);" "$(STEP_END "  the other way, mute rules: what each should match against what it matches")"
    fi
    printf '%s\n%s\n%s\n%s\n' "$STEP_START" "$(SWEEP "$(Tq "$1")" "$2")" "$(STEP_END "  the findings of the moved zones looked at again ($2 dispositions worked out)")" "$OUT"
    printf '%s\n' "$(DISPOSED after "$1")"
    if [ "${3:-}" = whole ]; then
      printf '%s\n' "SELECT '     afterwards, every exception whole: ' || ($EX_WHOLE);" "SELECT '     afterwards, every mute rule whole: ' || ($MR_WHOLE);"
    fi
    if [ "${4:-}" = back ]; then
      printf 'TRUNCATE m16.outbox_delivery, m16.outbox;\n'
      printf '%s\n%s\n%s\n' "$STEP_START" "$(BACK_SQL "$1")" "$(STEP_END "  moved back to the top")"
      printf '%s\n%s\n%s\n%s\n' "$STEP_START" "$(SWEEP "$(Tq "$1")" "$2")" "$(STEP_END "  the findings looked at again after the way back ($2)")" "$OUT"
      printf '%s\n' "$(DISPOSED "after the way back" "$1")"
    fi
    printf 'ROLLBACK;\n'; } > "$STAGE/d26-move.sql"; chmod a+r "$STAGE/d26-move.sql"
  psqlm "-At -f $STAGE/d26-move.sql" | grep -v -e '^SET$' -e '^DO$' -e '^BEGIN$' -e '^ROLLBACK$' -e '^CHECKPOINT$' -e '^CREATE TABLE$' -e '^TRUNCATE TABLE$' -e '^UPDATE ' -e '^DELETE ' -e '^INSERT ' -e '^$' || true
}

if part 0; then
echo "== 0. the three moves"
echo "the tree: $(one "SELECT count(*) FROM m16.zone_parent") zones in three levels; grants: $(one "SELECT count(*) FROM m16.scope_grant") to $(one "SELECT count(DISTINCT subject_ref) FROM m16.scope_grant") subjects"
echo "exceptions in effect whose scope is a zone: $(one "SELECT count(*) FROM m16.exception_request WHERE state = 'active' AND scope_kind = 'zone'"); mute rules in effect: $(one "SELECT count(*) FROM m16.mute_rule WHERE state = 'active'")"
echo "move 1: zone ${SN[0]} to under ${PN[0]}, the same top; move 2: zone ${SN[1]} and its ten to under top ${PN[1]}; move 3: top ${SN[2]} and the 110 under it to under zone ${PN[2]}"
head3 ""
fact3 "zones moved" "p_zones"
fact3 "zones that stop being above them" "p_nl"
fact3 "zones that start being above them" "p_ng"
fact3 "assets in the moved zones" "p_assets"
fact3 "open findings in the moved zones" "p_findings"
fi

if part 1; then
echo "== 1. the tree worked out from the parents"
z_sub() { SUB "${SN[$1]}"; }; z_line() { LINE "${SN[$1]}"; }
head3 "(ms per transaction)"
row3 "the zone and the zones under it" "z_sub"
row3 "the zone and the zones above it" "z_line"
mkcell "$UNDER_ALL"; echo "every zone with every zone it lies under, the whole tree ($(one "$UNDER_ALL") pairs): $(cell) ms"
fi

if part 2; then
echo "== 2. the numbers shown before a move, as a module that sees every zone"
head3 "what each answers"
fact3 "subjects that lose sight of the zone" "p_lose"
fact3 "subjects that gain sight of it" "p_gain"
fact3 "exceptions in effect on a zone that stops being above" "p_ex_l"
fact3 "  coverage of theirs in the moved zones, which would end (counted to 10,001)" "p_ex_end"
fact3 "exceptions in effect on a zone that starts being above" "p_ex_g"
fact3 "  findings of the moved zones they would cover (counted to 10,001)" "p_ex_new"
fact3 "mute rules on a zone that stops being above" "p_mr_l"
fact3 "  matches of theirs in the moved zones, which would end (counted to 10,001)" "p_mm_end"
fact3 "  the same, counted to the end" "u_mm_end"
fact3 "mute rules on a zone that starts being above" "p_mr_g"
fact3 "  findings of the moved zones they would match (counted to 10,001)" "p_mm_new"
fact3 "  the same, counted to the end" "u_mm_new"
head3 "how long each takes (ms per transaction)"
row3 "assets in the moved zones" "p_assets"
row3 "subjects that lose sight, subjects that gain sight" "p_scope"
row3 "exceptions: those of the lost zones, and their coverage that would end" "p_ex_lose"
row3 "exceptions: those of the gained zones, and the findings they would cover" "p_ex_gain"
row3 "mute rules: those of the lost zones, and their matches that would end" "p_mr_lose"
row3 "mute rules: those of the gained zones, and the findings they would match" "p_mr_gain"
row3 "  the same, counted to the end" "u_mm_new"
row3 "all of the above in one transaction" "p_all"
fi

if part 3; then
echo "== 3. the move, and the findings of the moved zones looked at again (each in a transaction that is rolled back)"
sql "TRUNCATE m16.outbox_delivery, m16.outbox;" >/dev/null
echo "before any move, every exception whose scope is a zone, whole: $(one "$EX_WHOLE")"
echo "before any move, every mute rule, whole: $(one "$MR_WHOLE")"
mv() { case " ${MOVES:-1 2 3} " in *" $1 "*) return 0 ;; *) return 1 ;; esac; }
if mv 1; then
echo "move 1: zone ${SN[0]} to under ${PN[0]}"
followed 0 all whole
fi
if mv 2; then
echo "move 2: zone ${SN[1]} and its ten to under top ${PN[1]}"
followed 1 all whole
echo "move 2 again, the disposition worked out only where coverage or matches changed"
followed 1 changed
fi
if mv 3; then
echo "move 3: top ${SN[2]} and the 110 under it to under zone ${PN[2]}, and back"
followed 2 all "" back
echo "move 3 again, the disposition worked out only where coverage or matches changed"
followed 2 changed "" back
fi
sql "VACUUM m16.exception_coverage; VACUUM m16.mute_match; VACUUM m16.core_finding; VACUUM m16.zone_under; VACUUM m16.zone_parent; VACUUM m16.outbox; VACUUM m16.outbox_delivery;" >/dev/null
fi

if part 4; then
echo "== 4. the other way: every exception and every mute rule in effect looked at whole, nothing moved"
echo "each ran twice; the first run read most of the findings from disk"
once "every exception whose scope is a zone: what it should cover against what it covers" "$EX_WHOLE;"
once "  again" "$EX_WHOLE;"
once "every mute rule: what it should match against what it matches" "$MR_WHOLE;"
once "  again" "$MR_WHOLE;"
fi
