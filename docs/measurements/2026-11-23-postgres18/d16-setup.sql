-- D16 (FEAT-0027, FEAT-0028): vulnerability findings at 3,000,000 rows, and threat intelligence that changes every day.
-- 300,000 assets in 1,000 zones (sizes skewed), 20,000 weaknesses of which 18,000 have a public identifier, and
-- 3,000,000 findings: one weakness on one asset at one place. The findings of a weakness are skewed too: the most
-- common weakness is on some 110,000 assets, most are on a handful. 85 % of the findings are open.
-- 206 weaknesses (1 %) are known to be exploited; 2,000 (10 %) have a probability of exploitation in the top tenth.
-- The findings are kept twice: once as FEAT-0027 writes them, and once with a copy of "known to be exploited" on
-- every finding, to see what that copy saves when reading and costs when the list of exploited weaknesses changes.
-- Intelligence: one source record for each of 330,000 public identifiers (a whole daily file of probabilities), of
-- which 18,000 are about a weakness the platform holds, and the staged file of the next day in which 70 % moved.
\set ON_ERROR_STOP 1
DROP SCHEMA IF EXISTS m16 CASCADE;
DROP ROLE IF EXISTS m16_module; DROP ROLE IF EXISTS m16_owner;
CREATE ROLE m16_owner NOLOGIN; CREATE ROLE m16_module NOLOGIN;
CREATE SCHEMA m16 AUTHORIZATION m16_owner;
GRANT USAGE ON SCHEMA m16 TO m16_module;
SET ROLE m16_owner;

CREATE TABLE m16.zone (id uuid PRIMARY KEY DEFAULT uuidv7(), n int NOT NULL UNIQUE);
INSERT INTO m16.zone (n) SELECT g FROM generate_series(0, 999) g;

CREATE TABLE m16.asset (id uuid PRIMARY KEY DEFAULT uuidv7(), n int NOT NULL UNIQUE, zone_id uuid NOT NULL, UNIQUE (id, zone_id));
INSERT INTO m16.asset (n, zone_id)
SELECT g, z.id FROM generate_series(0, 299999) g
JOIN LATERAL (SELECT floor(1000 * power(random(), 2) + g * 0)::int AS zi) r ON true
JOIN m16.zone z ON z.n = r.zi;

-- one in ten is a check of a scanner without a public identifier; one in 97 is known to be exploited
CREATE TABLE m16.weakness (
  id uuid PRIMARY KEY DEFAULT uuidv7(),
  n int NOT NULL UNIQUE,
  kind text NOT NULL,
  code text NOT NULL,
  code_key text NOT NULL,
  title text NOT NULL,
  category text NOT NULL DEFAULT 'software-vulnerability',
  severity_rank smallint NOT NULL,
  cvss_version text, cvss_vector text, cvss_base numeric(3,1),
  epss_score numeric(6,5), epss_percentile numeric(6,5), epss_on date,
  known_exploited boolean NOT NULL DEFAULT false, known_exploited_on date,
  exploit_available boolean,
  intel_updated_at timestamptz,
  created_at timestamptz NOT NULL DEFAULT now(), updated_at timestamptz NOT NULL DEFAULT now(), version int NOT NULL DEFAULT 0,
  UNIQUE (kind, code_key)
);
INSERT INTO m16.weakness (n, kind, code, code_key, title, severity_rank, cvss_version, cvss_vector, cvss_base, epss_score, epss_percentile, epss_on, known_exploited)
SELECT g,
       CASE WHEN g % 10 = 9 THEN 'scanner-check' ELSE 'cve' END,
       CASE WHEN g % 10 = 9 THEN 'scan-a:C-' || g ELSE 'CVE-2099-' || lpad(g::text, 7, '0') END,
       CASE WHEN g % 10 = 9 THEN 'scan-a:c-' || g ELSE 'CVE-2099-' || lpad(g::text, 7, '0') END,
       'weakness ' || g,
       CASE WHEN g % 20 = 0 THEN 1 WHEN g % 20 < 6 THEN 2 WHEN g % 20 < 16 THEN 3 ELSE 4 END,
       '3.1', 'CVSS:3.1/AV:N/AC:L/PR:N/UI:N/S:U/C:H/I:H/A:H', round((random() * 10)::numeric, 1),
       (power(random(), 4))::numeric(6,5), random()::numeric(6,5), DATE '2026-11-29',
       g % 97 = 3   -- 97 shares no factor with the 20 of the severity, so the exploited ones are of every severity
FROM generate_series(0, 19999) g;
UPDATE m16.weakness SET known_exploited_on = DATE '2026-06-01' WHERE known_exploited;
CREATE INDEX weakness_known_exploited ON m16.weakness (id) WHERE known_exploited;
CREATE INDEX weakness_epss ON m16.weakness (epss_percentile, id);

-- the findings as FEAT-0027 writes them
CREATE TABLE m16.finding_detail (
  id uuid PRIMARY KEY DEFAULT uuidv7(),
  finding_key uuid NOT NULL DEFAULT uuidv4(),
  asset_id uuid NOT NULL,
  zone_id uuid NOT NULL,
  weakness_id uuid NOT NULL,
  port int, protocol text, component text, path text,
  location_key text NOT NULL,
  state text NOT NULL,
  resolution text,
  duplicate_of_id uuid,
  severity_rank smallint NOT NULL,
  severity_source text NOT NULL DEFAULT 'reported',
  reported_severity_rank smallint NOT NULL,
  is_authenticated boolean NOT NULL,
  source_count smallint NOT NULL DEFAULT 1,
  category text NOT NULL,
  first_seen_at timestamptz NOT NULL,
  opened_at timestamptz NOT NULL,
  last_seen_at timestamptz NOT NULL,
  resolved_at timestamptz,
  created_at timestamptz NOT NULL DEFAULT now(), updated_at timestamptz NOT NULL DEFAULT now(), version int NOT NULL DEFAULT 0
);
INSERT INTO m16.finding_detail (asset_id, zone_id, weakness_id, component, location_key, state, resolution, severity_rank,
                                reported_severity_rank, is_authenticated, category, first_seen_at, opened_at, last_seen_at, resolved_at)
SELECT a.id, a.zone_id, w.id, 'pkg-' || (g % 5000), 'c:pkg-' || (g % 5000) || ':' || g,
       CASE WHEN r.s < 0.85 THEN 'open' ELSE 'resolved' END,
       CASE WHEN r.s < 0.85 THEN NULL ELSE 'not-seen' END,
       w.severity_rank, w.severity_rank, r.au < 0.7, w.category,
       now() - r.d * interval '300 days', now() - r.d * interval '300 days', now() - r.l * interval '7 days',
       CASE WHEN r.s < 0.85 THEN NULL ELSE now() - r.l * interval '7 days' END
FROM generate_series(1, 3000000) g
JOIN LATERAL (SELECT floor(300000 * random() + g * 0)::int AS ai, floor(20000 * power(random(), 3) + g * 0)::int AS wi,
                     random() + g * 0 AS s, random() + g * 0 AS au, random() + g * 0 AS d, random() + g * 0 AS l) r ON true
JOIN m16.asset a ON a.n = r.ai
JOIN m16.weakness w ON w.n = r.wi;
-- one asset with 200 findings of its own, to move between zones
INSERT INTO m16.finding_detail (asset_id, zone_id, weakness_id, component, location_key, state, severity_rank,
                                reported_severity_rank, is_authenticated, category, first_seen_at, opened_at, last_seen_at)
SELECT a.id, a.zone_id, w.id, 'pkg-x', 'c:pkg-x:' || w.n, 'open', w.severity_rank, w.severity_rank, true, w.category, now(), now(), now()
FROM m16.asset a, m16.weakness w WHERE a.n = 0 AND w.n BETWEEN 1000 AND 1199;

CREATE UNIQUE INDEX finding_same ON m16.finding_detail (asset_id, weakness_id, location_key);
-- the order of the list: most severe first, then the one seen first
CREATE INDEX finding_zone_sev ON m16.finding_detail (zone_id, state, severity_rank, first_seen_at, id);
CREATE INDEX finding_sev ON m16.finding_detail (state, severity_rank, first_seen_at, id);
-- three candidates for "the findings of one weakness"; the run drops the ones a row of its tables does without
CREATE INDEX finding_weakness_zone ON m16.finding_detail (weakness_id, zone_id, id);
CREATE INDEX finding_weakness_order ON m16.finding_detail (weakness_id, state, severity_rank, first_seen_at, id, zone_id);
CREATE INDEX finding_weakness_zone_order ON m16.finding_detail (weakness_id, zone_id, state, severity_rank, first_seen_at, id);
CREATE INDEX finding_asset ON m16.finding_detail (asset_id, state);
ALTER TABLE m16.finding_detail ADD FOREIGN KEY (asset_id, zone_id) REFERENCES m16.asset (id, zone_id) ON UPDATE CASCADE;
ALTER TABLE m16.finding_detail ENABLE ROW LEVEL SECURITY;
CREATE POLICY in_scope ON m16.finding_detail
  USING (zone_id = ANY ((SELECT string_to_array(current_setting('app.zones', true), ',')::uuid[])::uuid[]));

-- the same findings with a copy of "known to be exploited", and an index that only holds the open ones that are
CREATE TABLE m16.finding_copy (LIKE m16.finding_detail INCLUDING DEFAULTS, is_known_exploited boolean NOT NULL DEFAULT false);
INSERT INTO m16.finding_copy
SELECT f.*, w.known_exploited FROM m16.finding_detail f JOIN m16.weakness w ON w.id = f.weakness_id;
ALTER TABLE m16.finding_copy ADD PRIMARY KEY (id);
CREATE INDEX finding_copy_zone_sev ON m16.finding_copy (zone_id, state, severity_rank, first_seen_at, id);
CREATE INDEX finding_copy_sev ON m16.finding_copy (state, severity_rank, first_seen_at, id);
CREATE INDEX finding_copy_weakness ON m16.finding_copy (weakness_id, zone_id, id);
CREATE INDEX finding_copy_asset ON m16.finding_copy (asset_id, state);
CREATE INDEX finding_copy_exploited_zone ON m16.finding_copy (zone_id, severity_rank, first_seen_at, id) WHERE is_known_exploited AND state = 'open';
CREATE INDEX finding_copy_exploited ON m16.finding_copy (severity_rank, first_seen_at, id) WHERE is_known_exploited AND state = 'open';
ALTER TABLE m16.finding_copy ENABLE ROW LEVEL SECURITY;
CREATE POLICY in_scope ON m16.finding_copy
  USING (zone_id = ANY ((SELECT string_to_array(current_setting('app.zones', true), ',')::uuid[])::uuid[]));

-- intelligence: the source records of one source of probabilities, one for each public identifier it knows
CREATE TABLE m16.intel_source_record (
  id uuid PRIMARY KEY DEFAULT uuidv7(),
  data_source_id uuid NOT NULL,
  source_record_id text NOT NULL,
  source_updated_at timestamptz,
  first_seen_at timestamptz NOT NULL DEFAULT now(),
  last_seen_at timestamptz NOT NULL DEFAULT now(),
  source_gone_at timestamptz,
  ingest_run_id uuid,
  raw jsonb NOT NULL,
  raw_hash bytea NOT NULL,
  weakness_kind text NOT NULL,
  weakness_code_key text NOT NULL,
  attributes jsonb NOT NULL,
  created_at timestamptz NOT NULL DEFAULT now(), updated_at timestamptz NOT NULL DEFAULT now(), version int NOT NULL DEFAULT 0,
  UNIQUE (data_source_id, source_record_id)
);
CREATE TABLE m16.source (name text PRIMARY KEY, id uuid NOT NULL DEFAULT uuidv7());
INSERT INTO m16.source (name) VALUES ('epss');
INSERT INTO m16.intel_source_record (data_source_id, source_record_id, source_updated_at, raw, raw_hash, weakness_kind, weakness_code_key, attributes)
SELECT s.id, c.code, TIMESTAMPTZ '2026-11-29 00:00+00', c.raw, sha256(convert_to(c.raw::text, 'UTF8')), 'cve', c.code, c.raw
FROM m16.source s,
     LATERAL (SELECT 'CVE-2099-' || lpad(g::text, 7, '0') AS code,
                     jsonb_build_object('score', (power(random(), 4))::numeric(6,5), 'percentile', random()::numeric(6,5)) AS raw
              FROM generate_series(0, 329999) g) c
WHERE s.name = 'epss';
CREATE INDEX intel_about ON m16.intel_source_record (weakness_kind, weakness_code_key);
-- the next day's file as it waits in the staging table of the run: 70 % of the rows carry new numbers
CREATE TABLE m16.stage (position int PRIMARY KEY, cve text NOT NULL, score numeric(6,5) NOT NULL, percentile numeric(6,5) NOT NULL);
INSERT INTO m16.stage
SELECT g, r.source_record_id,
       CASE WHEN random() < 0.7 THEN (power(random(), 4))::numeric(6,5) ELSE (r.raw->>'score')::numeric(6,5) END,
       CASE WHEN random() < 0.7 THEN random()::numeric(6,5) ELSE (r.raw->>'percentile')::numeric(6,5) END
FROM (SELECT source_record_id, raw, row_number() OVER (ORDER BY source_record_id) AS g FROM m16.intel_source_record) r;

GRANT SELECT, INSERT, UPDATE, DELETE ON ALL TABLES IN SCHEMA m16 TO m16_module;

-- scopes: one zone of middling size, 20 and 100 zones around it in the ranking by size, and every zone
CREATE TABLE m16.scope_set (n int PRIMARY KEY, zones text NOT NULL, findings bigint);
WITH sized AS (SELECT z.id AS zone_id, count(f.id) AS c FROM m16.zone z LEFT JOIN m16.finding_detail f ON f.zone_id = z.id AND f.state = 'open' GROUP BY 1),
     ranked AS (SELECT zone_id, c, row_number() OVER (ORDER BY c DESC, zone_id) AS rn FROM sized)
INSERT INTO m16.scope_set
SELECT 1, string_agg(zone_id::text, ','), sum(c) FROM ranked WHERE rn = 100
UNION ALL SELECT 20, string_agg(zone_id::text, ','), sum(c) FROM ranked WHERE rn BETWEEN 91 AND 110
UNION ALL SELECT 100, string_agg(zone_id::text, ','), sum(c) FROM ranked WHERE rn BETWEEN 51 AND 150
UNION ALL SELECT 1000, string_agg(zone_id::text, ','), sum(c) FROM ranked;
-- 100 assets anywhere, to read the findings of one asset
CREATE TABLE m16.pick (b int PRIMARY KEY, asset_id uuid NOT NULL);
INSERT INTO m16.pick SELECT b, (SELECT id FROM m16.asset WHERE n = 1 + b * 2999) FROM generate_series(0, 99) b;
-- what the caller of each scope would find for the filters the run uses
CREATE TABLE m16.scope_facts AS
SELECT s.n AS zones,
       count(*) FILTER (WHERE f.state = 'open') AS open,
       count(*) FILTER (WHERE f.state = 'open' AND w.n = 0) AS most_common,
       count(*) FILTER (WHERE f.state = 'open' AND w.n = 5000) AS a_rare_one,
       count(*) FILTER (WHERE f.state = 'open' AND w.known_exploited) AS exploited,
       count(*) FILTER (WHERE f.state = 'open' AND w.epss_percentile >= 0.9) AS top_tenth
FROM m16.scope_set s
JOIN m16.finding_detail f ON f.zone_id = ANY (string_to_array(s.zones, ',')::uuid[])
JOIN m16.weakness w ON w.id = f.weakness_id
GROUP BY 1;
GRANT SELECT ON m16.scope_set, m16.pick, m16.scope_facts, m16.zone, m16.source TO m16_module;
RESET ROLE;
VACUUM (ANALYZE) m16.asset; VACUUM (ANALYZE) m16.weakness; VACUUM (ANALYZE) m16.finding_detail; VACUUM (ANALYZE) m16.finding_copy;
VACUUM (ANALYZE) m16.intel_source_record; VACUUM (ANALYZE) m16.stage;
SELECT zones, open, most_common, a_rare_one, exploited, top_tenth FROM m16.scope_facts ORDER BY zones;
