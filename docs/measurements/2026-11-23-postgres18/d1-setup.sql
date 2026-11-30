-- D1 (ZONE-Q04): where the zone scope is applied. Two identical tables of 2,000,000 assets in 400 zones:
-- one without row-level security, where the query writes the condition, and one with a policy.
\set ON_ERROR_STOP 1
CREATE EXTENSION IF NOT EXISTS pg_bigm;
DROP SCHEMA IF EXISTS m1 CASCADE;
DROP ROLE IF EXISTS m1_other; DROP ROLE IF EXISTS m1_module; DROP ROLE IF EXISTS m1_owner;
CREATE ROLE m1_owner NOLOGIN; CREATE ROLE m1_module NOLOGIN; CREATE ROLE m1_other NOLOGIN;
CREATE SCHEMA m1 AUTHORIZATION m1_owner;
GRANT USAGE ON SCHEMA m1 TO m1_module, m1_other;
SET ROLE m1_owner;

CREATE TABLE m1.zone (id uuid PRIMARY KEY DEFAULT uuidv7(), code text NOT NULL UNIQUE);
INSERT INTO m1.zone (code) SELECT 'z' || lpad(g::text, 3, '0') FROM generate_series(0, 399) g;

CREATE TABLE m1.asset_plain (
  id uuid PRIMARY KEY DEFAULT uuidv7(),
  zone_id uuid NOT NULL,
  name text NOT NULL,
  asset_type text NOT NULL,
  created_at timestamptz NOT NULL DEFAULT now()
);
-- skewed: a few zones hold most assets (zone index = 400 * u^2)
INSERT INTO m1.asset_plain (zone_id, name, asset_type)
SELECT z.id, 'host-' || lpad(g::text, 7, '0'), (ARRAY['server','desktop','laptop','switch','firewall','virtual'])[1 + g % 6]
FROM generate_series(1, 2000000) g
JOIN LATERAL (SELECT floor(400 * power(random(), 2) + g * 0)::int AS zi) r ON true
JOIN m1.zone z ON z.code = 'z' || lpad(r.zi::text, 3, '0');
CREATE TABLE m1.asset_rls (LIKE m1.asset_plain INCLUDING ALL);
INSERT INTO m1.asset_rls SELECT * FROM m1.asset_plain;

-- the same indexes on both
CREATE INDEX asset_plain_zone_name ON m1.asset_plain (zone_id, name, id);
CREATE INDEX asset_plain_name ON m1.asset_plain (name, id) INCLUDE (zone_id, asset_type);
CREATE INDEX asset_plain_type_name ON m1.asset_plain (asset_type, name, id) INCLUDE (zone_id);
CREATE INDEX asset_plain_name_bigm ON m1.asset_plain USING gin (name gin_bigm_ops);
CREATE INDEX asset_rls_zone_name ON m1.asset_rls (zone_id, name, id);
CREATE INDEX asset_rls_name ON m1.asset_rls (name, id) INCLUDE (zone_id, asset_type);
CREATE INDEX asset_rls_type_name ON m1.asset_rls (asset_type, name, id) INCLUDE (zone_id);
CREATE INDEX asset_rls_name_bigm ON m1.asset_rls USING gin (name gin_bigm_ops);

-- the policy: the same expression the plain queries write themselves
ALTER TABLE m1.asset_rls ENABLE ROW LEVEL SECURITY;
CREATE POLICY in_scope ON m1.asset_rls FOR SELECT
  USING (zone_id = ANY (string_to_array(current_setting('app.zones', true), ',')::uuid[]));
GRANT SELECT ON m1.asset_plain, m1.asset_rls, m1.zone TO m1_module;

-- what another module would read (DC-19): a view owned by the owner
CREATE VIEW m1.pub_asset_condition AS
  SELECT id, zone_id, name, asset_type FROM m1.asset_plain
  WHERE zone_id = ANY (string_to_array(current_setting('app.zones', true), ',')::uuid[]);
CREATE VIEW m1.pub_asset_rls AS SELECT id, zone_id, name, asset_type FROM m1.asset_rls;
GRANT SELECT ON m1.pub_asset_condition, m1.pub_asset_rls TO m1_other;

-- three scopes: 1 zone (a mid-sized one), 20 zones, 200 zones
CREATE TABLE m1.scope_set (n int PRIMARY KEY, zones text NOT NULL, assets bigint);
WITH sized AS (SELECT zone_id, count(*) c FROM m1.asset_plain GROUP BY 1),
     ranked AS (SELECT zone_id, c, row_number() OVER (ORDER BY c DESC) rn FROM sized)
INSERT INTO m1.scope_set
SELECT n, string_agg(zone_id::text, ','), sum(c)
FROM (VALUES (1), (20), (200)) v(n)
JOIN ranked ON (n = 1 AND rn = 200) OR (n = 20 AND rn BETWEEN 191 AND 210) OR (n = 200 AND rn BETWEEN 101 AND 300)
GROUP BY n;
GRANT SELECT ON m1.scope_set TO m1_module, m1_other;
RESET ROLE;
ANALYZE m1.asset_plain; ANALYZE m1.asset_rls; ANALYZE m1.zone;
SELECT n, assets, length(zones) AS setting_bytes FROM m1.scope_set ORDER BY n;
SELECT pg_size_pretty(pg_total_relation_size('m1.asset_plain')) AS table_with_indexes;
