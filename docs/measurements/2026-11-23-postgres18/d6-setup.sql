-- D6 (FEAT-0007): what the first zone-governed table with child tables needs to know.
-- 300,000 assets in 1,000 zones with two addresses each, three ways to keep the addresses inside the zone scope:
--   plain: no zone column and no policy on the address table (the caller joins the asset table)
--   rls:   the address row carries the zone of its asset, kept in step by a composite foreign key, with its own policy
--   sub:   the address table has a policy that looks its asset up
\set ON_ERROR_STOP 1
DROP SCHEMA IF EXISTS m6 CASCADE;
DROP ROLE IF EXISTS m6_module; DROP ROLE IF EXISTS m6_owner;
CREATE ROLE m6_owner NOLOGIN; CREATE ROLE m6_module NOLOGIN;
CREATE SCHEMA m6 AUTHORIZATION m6_owner;
GRANT USAGE ON SCHEMA m6 TO m6_module;
SET ROLE m6_owner;

CREATE TABLE m6.zone (id uuid PRIMARY KEY DEFAULT uuidv7(), n int NOT NULL UNIQUE);
INSERT INTO m6.zone (n) SELECT g FROM generate_series(0, 999) g;

CREATE TABLE m6.asset_plain (
  id uuid PRIMARY KEY DEFAULT uuidv7(),
  zone_id uuid NOT NULL,
  name text NOT NULL,
  UNIQUE (id, zone_id)
);
INSERT INTO m6.asset_plain (zone_id, name)
SELECT z.id, 'host-' || lpad(g::text, 7, '0')
FROM generate_series(1, 300000) g
JOIN LATERAL (SELECT floor(1000 * power(random(), 2) + g * 0)::int AS zi) r ON true
JOIN m6.zone z ON z.n = r.zi;
CREATE INDEX asset_plain_zone_name ON m6.asset_plain (zone_id, name, id);
CREATE TABLE m6.asset_rls (LIKE m6.asset_plain INCLUDING ALL);
INSERT INTO m6.asset_rls SELECT * FROM m6.asset_plain;

CREATE TABLE m6.address_plain (
  id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  asset_id uuid NOT NULL REFERENCES m6.asset_plain (id),
  address inet NOT NULL
);
CREATE TABLE m6.address_rls (
  id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  asset_id uuid NOT NULL,
  zone_id uuid NOT NULL,
  address inet NOT NULL,
  FOREIGN KEY (asset_id, zone_id) REFERENCES m6.asset_rls (id, zone_id) ON UPDATE CASCADE
);
CREATE TABLE m6.address_sub (
  id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  asset_id uuid NOT NULL REFERENCES m6.asset_rls (id),
  address inet NOT NULL
);
-- two addresses for each asset, out of the documentation range 2001:db8::/32
WITH numbered AS (SELECT id, zone_id, row_number() OVER (ORDER BY id) AS rn FROM m6.asset_plain),
     pairs AS (SELECT id, zone_id, '2001:db8::'::inet + (rn * 2 + k) AS address FROM numbered, generate_series(0, 1) k),
     a AS (INSERT INTO m6.address_plain (asset_id, address) SELECT id, address FROM pairs),
     b AS (INSERT INTO m6.address_rls (asset_id, zone_id, address) SELECT id, zone_id, address FROM pairs)
INSERT INTO m6.address_sub (asset_id, address) SELECT id, address FROM pairs;
CREATE INDEX address_plain_asset ON m6.address_plain (asset_id);
CREATE INDEX address_plain_address ON m6.address_plain (address);
CREATE INDEX address_rls_asset ON m6.address_rls (asset_id, zone_id);
CREATE INDEX address_rls_address ON m6.address_rls (address);
CREATE INDEX address_sub_asset ON m6.address_sub (asset_id);
CREATE INDEX address_sub_address ON m6.address_sub (address);

ALTER TABLE m6.asset_rls ENABLE ROW LEVEL SECURITY;
ALTER TABLE m6.address_rls ENABLE ROW LEVEL SECURITY;
ALTER TABLE m6.address_sub ENABLE ROW LEVEL SECURITY;
CREATE POLICY in_scope ON m6.asset_rls
  USING (zone_id = ANY ((SELECT string_to_array(current_setting('app.zones', true), ',')::uuid[])::uuid[]));
CREATE POLICY in_scope ON m6.address_rls
  USING (zone_id = ANY ((SELECT string_to_array(current_setting('app.zones', true), ',')::uuid[])::uuid[]));
CREATE POLICY in_scope ON m6.address_sub
  USING (EXISTS (SELECT 1 FROM m6.asset_rls a WHERE a.id = asset_id));
GRANT SELECT, INSERT, UPDATE, DELETE ON ALL TABLES IN SCHEMA m6 TO m6_module;

-- scopes: 20 zones around the middle of the size ranking, and every zone
CREATE TABLE m6.scope_set (n int PRIMARY KEY, zones text NOT NULL, assets bigint);
WITH sized AS (SELECT z.id AS zone_id, count(a.id) AS c FROM m6.zone z LEFT JOIN m6.asset_plain a ON a.zone_id = z.id GROUP BY 1),
     ranked AS (SELECT zone_id, c, row_number() OVER (ORDER BY c DESC, zone_id) AS rn FROM sized)
INSERT INTO m6.scope_set
SELECT 20, string_agg(zone_id::text, ','), sum(c) FROM ranked WHERE rn BETWEEN 91 AND 110
UNION ALL
SELECT 1000, string_agg(zone_id::text, ','), sum(c) FROM ranked;

-- 100 batches of 1,000 assets anywhere, and 100 pages of 50 assets inside the scope of 20 zones
CREATE TABLE m6.batch (b int PRIMARY KEY, ids uuid[] NOT NULL);
INSERT INTO m6.batch
SELECT b, array_agg(id) FROM (SELECT id, (row_number() OVER (ORDER BY random()) - 1) / 1000 AS b FROM m6.asset_plain) s WHERE b < 100 GROUP BY b;
CREATE TABLE m6.page (b int PRIMARY KEY, ids uuid[] NOT NULL);
INSERT INTO m6.page
SELECT b, array_agg(id) FROM (
  SELECT a.id, (row_number() OVER (ORDER BY random()) - 1) / 50 AS b
  FROM m6.asset_plain a
  WHERE a.zone_id = ANY ((SELECT string_to_array(zones, ',')::uuid[] FROM m6.scope_set WHERE n = 20)::uuid[])) s
WHERE b < 100 GROUP BY b;
GRANT SELECT ON m6.scope_set, m6.batch, m6.page, m6.zone TO m6_module;
RESET ROLE;
VACUUM (ANALYZE) m6.asset_plain; VACUUM (ANALYZE) m6.asset_rls;
VACUUM (ANALYZE) m6.address_plain; VACUUM (ANALYZE) m6.address_rls; VACUUM (ANALYZE) m6.address_sub;
SELECT n AS zones_in_scope, assets, length(zones) AS setting_bytes FROM m6.scope_set ORDER BY n;
