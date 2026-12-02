-- D19 (FEAT-0031): exceptions and mute rules on the findings of D16 to D18 (300,000 assets, 2,540,000 open findings of
-- 20,000 weaknesses, every asset with its score); run d18-run.sh first.
-- Adds what an exception leaves on a finding besides its disposition (the effect on the score and the residual risk),
-- a tree over the 1,000 zones, 2,000 exceptions in effect on weaknesses with the findings each covers, and 1,000 mute
-- rules in effect with the findings each matches. Requests and rules are made from findings picked by a hash of their
-- identifier, so a weakness with many findings is asked about more often, as it would be, and every run picks the same.
\set ON_ERROR_STOP 1
SET ROLE m16_owner;
TRUNCATE m16.outbox, m16.outbox_delivery;
DROP TABLE IF EXISTS m16.exception_coverage, m16.exception_scope_asset, m16.exception_request, m16.mute_match, m16.mute_rule,
  m16.zone_under, m16.subject_open, m16.finding_pick, m16.pending_asset, m16.seed;
ALTER TABLE m16.core_finding ADD COLUMN IF NOT EXISTS score_effect text, ADD COLUMN IF NOT EXISTS residual_risk text;
UPDATE m16.core_finding SET disposition = 'none', disposition_ref = NULL, rate_effect = NULL, score_effect = NULL, residual_risk = NULL
WHERE disposition <> 'none' OR score_effect IS NOT NULL;
-- a run of d19-run.sh that stopped half way leaves one weakness marked as known to be exploited
UPDATE m16.weakness SET known_exploited = false WHERE known_exploited AND known_exploited_on IS NULL;

-- A tree over the zones: 0 to 9 are the tops, the parent of zone n is n / 10. One row for a zone and each zone it lies
-- under, itself included. It stands for what a module works out from core.pub_zone (the parent of every zone).
CREATE TABLE m16.zone_under AS
  SELECT z.id AS zone_id, a.id AS under_id, z.n AS zone_n, a.n AS under_n
  FROM m16.zone z JOIN m16.zone a ON a.n = z.n OR (z.n >= 10 AND a.n = z.n / 10) OR (z.n >= 100 AND a.n = z.n / 100);
ALTER TABLE m16.zone_under ADD PRIMARY KEY (zone_id, under_id);
CREATE INDEX zone_under_under ON m16.zone_under (under_id, zone_id);

CREATE TABLE m16.subject_open AS SELECT subject_id, count(*)::int AS open_count FROM m16.core_finding WHERE state = 'open' GROUP BY 1;
ALTER TABLE m16.subject_open ADD PRIMARY KEY (subject_id);

-- 3,000 open findings, one in 500 by a hash of the identifier: 1 to 2,000 seed the requests, the rest the mute rules.
-- (Not TABLESAMPLE ... REPEATABLE: it picks the same places in the table every time, and this setup moves the rows it
-- picked, so a second run would find most of those places empty.)
CREATE TABLE m16.seed AS
  SELECT row_number() OVER (ORDER BY md5(s.id::text))::int AS n, s.id AS finding_id, s.subject_id, s.zone_id, s.asset_id, z.n AS zone_n, so.open_count
  FROM (SELECT id, subject_id, zone_id, asset_id FROM m16.core_finding WHERE state = 'open' AND abs(hashtext(id::text)) % 500 = 19) s
  JOIN m16.zone z ON z.id = s.zone_id JOIN m16.subject_open so ON so.subject_id = s.subject_id;
DELETE FROM m16.seed WHERE n > 3000;

-- Requests. Scope: 1 to 800 name findings, 801 to 1,200 name an asset, 1,201 to 1,800 are a weakness in a zone and the
-- zones under it (most a zone of the lowest level, some its parent, a few the top), 1,801 to 2,000 a whole weakness.
-- Kind: two in five a compensating control (the residual risk low, medium or high), one in ten a false positive, the
-- rest count as before (risk accepted, waiting for maintenance, no fix).
CREATE TABLE m16.exception_request (
  id uuid PRIMARY KEY DEFAULT uuidv7(),
  n int NOT NULL UNIQUE,
  kind text NOT NULL,
  state text NOT NULL DEFAULT 'active',
  subject_kind text NOT NULL DEFAULT 'weakness',
  subject_id uuid NOT NULL,
  scope_kind text NOT NULL,
  scope_zone_id uuid,
  rate_effect text NOT NULL,
  score_effect text NOT NULL,
  residual_risk text,
  decided_at timestamptz NOT NULL
);
INSERT INTO m16.exception_request (n, kind, subject_id, scope_kind, scope_zone_id, rate_effect, score_effect, residual_risk, decided_at)
SELECT s.n,
       k.kind, s.subject_id,
       CASE WHEN s.n <= 800 THEN 'finding' WHEN s.n <= 1200 THEN 'asset' WHEN s.n <= 1800 THEN 'zone' ELSE 'weakness' END,
       CASE WHEN s.n > 1200 AND s.n <= 1800 THEN
         (SELECT a.id FROM m16.zone a WHERE a.n = CASE WHEN s.n <= 1680 OR s.zone_n < 10 THEN s.zone_n
                                                     WHEN s.n <= 1780 OR s.zone_n < 100 THEN s.zone_n / 10
                                                     ELSE s.zone_n / 100 END) END,
       CASE k.kind WHEN 'compensating' THEN 'compliant' WHEN 'false-positive' THEN 'excluded' ELSE 'none' END,
       CASE k.kind WHEN 'compensating' THEN 'residual' WHEN 'false-positive' THEN 'excluded' ELSE 'none' END,
       CASE WHEN k.kind IN ('compensating', 'risk-accepted', 'no-fix') THEN (ARRAY['low', 'medium', 'high'])[s.n % 3 + 1] END,
       now() - make_interval(days => s.n % 90, secs => s.n)
FROM m16.seed s
CROSS JOIN LATERAL (SELECT CASE WHEN s.n % 20 < 8 THEN 'compensating' WHEN s.n % 20 < 10 THEN 'false-positive' WHEN s.n % 20 < 14 THEN 'risk-accepted'
                                WHEN s.n % 20 < 17 THEN 'maintenance' ELSE 'no-fix' END AS kind) k
WHERE s.n <= 2000 AND (s.n <= 1800 OR s.open_count <= 300);
CREATE INDEX exception_request_subject ON m16.exception_request (subject_kind, subject_id) WHERE state = 'active';

CREATE TABLE m16.exception_scope_asset (request_id uuid NOT NULL, asset_id uuid NOT NULL, PRIMARY KEY (request_id, asset_id));
INSERT INTO m16.exception_scope_asset SELECT r.id, s.asset_id FROM m16.exception_request r JOIN m16.seed s ON s.n = r.n WHERE r.scope_kind = 'asset';

CREATE TABLE m16.exception_coverage (
  request_id uuid NOT NULL,
  finding_id uuid NOT NULL,
  zone_id uuid NOT NULL,
  covered_at timestamptz NOT NULL DEFAULT now(),
  is_after_approval boolean NOT NULL DEFAULT false,
  ended_at timestamptz
);
-- named findings: the seed and up to four more of the same weakness in the same zone
INSERT INTO m16.exception_coverage (request_id, finding_id, zone_id)
SELECT r.id, f.id, f.zone_id
FROM m16.exception_request r JOIN m16.seed s ON s.n = r.n
CROSS JOIN LATERAL (SELECT c.id, c.zone_id FROM m16.core_finding c
                    WHERE c.subject_kind = 'weakness' AND c.subject_id = s.subject_id AND c.zone_id = s.zone_id AND c.state = 'open'
                    ORDER BY (c.id = s.finding_id) DESC, c.id LIMIT 1 + s.n % 5) f
WHERE r.scope_kind = 'finding';
INSERT INTO m16.exception_coverage (request_id, finding_id, zone_id)
SELECT r.id, c.id, c.zone_id
FROM m16.exception_request r JOIN m16.exception_scope_asset sa ON sa.request_id = r.id
JOIN m16.core_finding c ON c.asset_id = sa.asset_id AND c.subject_kind = 'weakness' AND c.subject_id = r.subject_id AND c.state = 'open'
WHERE r.scope_kind = 'asset';
INSERT INTO m16.exception_coverage (request_id, finding_id, zone_id)
SELECT r.id, c.id, c.zone_id
FROM m16.exception_request r JOIN m16.zone_under u ON u.under_id = r.scope_zone_id
JOIN m16.core_finding c ON c.subject_kind = 'weakness' AND c.subject_id = r.subject_id AND c.zone_id = u.zone_id AND c.state = 'open'
WHERE r.scope_kind = 'zone';
INSERT INTO m16.exception_coverage (request_id, finding_id, zone_id)
SELECT r.id, c.id, c.zone_id
FROM m16.exception_request r JOIN m16.core_finding c ON c.subject_kind = 'weakness' AND c.subject_id = r.subject_id AND c.state = 'open'
WHERE r.scope_kind = 'weakness';
-- a request that would cover more than 5,000 findings is refused when it is submitted
DELETE FROM m16.exception_request r WHERE (SELECT count(*) FROM m16.exception_coverage v WHERE v.request_id = r.id) > 5000;
DELETE FROM m16.exception_coverage v WHERE NOT EXISTS (SELECT 1 FROM m16.exception_request r WHERE r.id = v.request_id);
CREATE UNIQUE INDEX exception_coverage_open ON m16.exception_coverage (request_id, finding_id) WHERE ended_at IS NULL;
CREATE INDEX exception_coverage_finding ON m16.exception_coverage (finding_id) WHERE ended_at IS NULL;

-- Mute rules. 1 to 880: one weakness in the zone of its seed and the zones under it, high and below or medium and below.
-- 881 to 980: every finding of a zone of the lowest level, low only (70) or medium and below (30). 981 to 1,000: every
-- finding of a zone with ten under it, low only.
CREATE TABLE m16.mute_rule (
  id uuid PRIMARY KEY DEFAULT uuidv7(),
  n int NOT NULL UNIQUE,
  zone_id uuid NOT NULL,
  subject_id uuid,
  max_severity_rank smallint NOT NULL,
  state text NOT NULL DEFAULT 'active',
  created_at timestamptz NOT NULL DEFAULT now()
);
INSERT INTO m16.mute_rule (n, zone_id, subject_id, max_severity_rank, created_at)
SELECT s.n - 2000,
       (SELECT a.id FROM m16.zone a WHERE a.n = CASE WHEN s.n - 2000 <= 880 THEN s.zone_n WHEN s.n - 2000 <= 980 THEN 100 + s.zone_n % 900
                                                   ELSE 10 + s.zone_n % 90 END),
       CASE WHEN s.n - 2000 <= 880 THEN s.subject_id END,
       CASE WHEN s.n - 2000 <= 880 THEN CASE WHEN s.n % 3 = 0 THEN 2 ELSE 3 END WHEN s.n - 2000 <= 950 THEN 4 WHEN s.n - 2000 <= 980 THEN 3 ELSE 4 END,
       now() - make_interval(days => s.n % 60, secs => s.n)
FROM m16.seed s WHERE s.n > 2000;
CREATE INDEX mute_rule_zone ON m16.mute_rule (zone_id) WHERE state = 'active';

CREATE TABLE m16.mute_match (
  mute_rule_id uuid NOT NULL,
  finding_id uuid NOT NULL,
  zone_id uuid NOT NULL,
  matched_at timestamptz NOT NULL DEFAULT now(),
  ended_at timestamptz
);
-- a finding of the highest severity matches no rule, nor does a finding of a weakness known to be exploited
INSERT INTO m16.mute_match (mute_rule_id, finding_id, zone_id)
SELECT m.id, c.id, c.zone_id
FROM m16.mute_rule m JOIN m16.zone_under u ON u.under_id = m.zone_id
JOIN m16.core_finding c ON c.zone_id = u.zone_id AND c.state = 'open'
WHERE CASE c.severity WHEN 'critical' THEN 1 WHEN 'high' THEN 2 WHEN 'medium' THEN 3 ELSE 4 END >= m.max_severity_rank
  AND c.severity <> 'critical' AND (m.subject_id IS NULL OR c.subject_id = m.subject_id)
  AND NOT EXISTS (SELECT 1 FROM m16.weakness w WHERE w.id = c.subject_id AND w.known_exploited);
CREATE UNIQUE INDEX mute_match_open ON m16.mute_match (mute_rule_id, finding_id) WHERE ended_at IS NULL;
CREATE INDEX mute_match_finding ON m16.mute_match (finding_id) WHERE ended_at IS NULL;

-- The disposition of each finding. Under an exception: the one with the strongest effect, then the one decided first.
-- Under no exception but a mute rule: muted, by the rule that was made first. Under neither: none.
UPDATE m16.core_finding c
SET disposition = 'excepted', disposition_ref = g.ref, rate_effect = g.rate_effect, score_effect = g.score_effect, residual_risk = g.residual_risk
FROM (SELECT DISTINCT ON (v.finding_id) v.finding_id, r.id AS ref, r.rate_effect, r.score_effect,
             CASE WHEN r.score_effect = 'residual' THEN r.residual_risk END AS residual_risk
      FROM m16.exception_coverage v JOIN m16.exception_request r ON r.id = v.request_id
      ORDER BY v.finding_id, CASE r.rate_effect WHEN 'excluded' THEN 1 WHEN 'compliant' THEN 2 ELSE 3 END, r.decided_at, r.n) g
WHERE c.id = g.finding_id;
UPDATE m16.core_finding c SET disposition = 'muted', disposition_ref = g.ref
FROM (SELECT DISTINCT ON (mm.finding_id) mm.finding_id, mm.mute_rule_id AS ref
      FROM m16.mute_match mm JOIN m16.mute_rule mr ON mr.id = mm.mute_rule_id ORDER BY mm.finding_id, mr.created_at, mr.n) g
WHERE c.id = g.finding_id AND c.disposition = 'none';

-- 200 batches of 500 open findings, as the events of findings that were just registered would arrive
CREATE TABLE m16.finding_pick AS
  SELECT b, array_agg(id) AS ids
  FROM (SELECT ((row_number() OVER (ORDER BY md5(id::text)) - 1) / 500)::int AS b, id
        FROM m16.core_finding WHERE state = 'open' AND abs(hashtext(id::text)) % 20 = 7) s
  WHERE b < 200 GROUP BY b;
ALTER TABLE m16.finding_pick ADD PRIMARY KEY (b);
-- the queue of assets whose score is to be worked out again
CREATE TABLE m16.pending_asset (asset_id uuid PRIMARY KEY, queued_at timestamptz NOT NULL DEFAULT now());

GRANT SELECT ON m16.exception_request, m16.exception_coverage, m16.mute_rule, m16.mute_match, m16.zone_under, m16.finding_pick TO m16_module;
RESET ROLE;
VACUUM (ANALYZE) m16.core_finding;
ANALYZE m16.exception_request; ANALYZE m16.exception_coverage; ANALYZE m16.mute_rule; ANALYZE m16.mute_match; ANALYZE m16.zone_under;
