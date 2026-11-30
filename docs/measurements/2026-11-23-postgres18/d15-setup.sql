-- D15 (FEAT-0026): tags and criticality on assets.
-- 300,000 assets in 1,000 zones; 40 tags, the first four on 30 %, 10 %, 1 % and 0.1 % of the assets, the rest on 0.5 % each.
-- Which tags an asset carries is kept three ways, one table of assets for each:
--   join: only in the table of pairs (asset, tag, where the tag comes from); the asset row knows nothing
--   arr:  also as an array of tag identifiers on the asset row, with a GIN index
--   json: also as a JSON array on the asset row, with a GIN index
--   zone: only in the table of pairs, and each pair carries the zone of its asset (a composite foreign key keeps it in
--         step, as for the addresses of FEAT-0007); the table of pairs has the zone policy itself
-- The pairs are in one table per way too, so that a write touches only its own way.
\set ON_ERROR_STOP 1
DROP SCHEMA IF EXISTS m15 CASCADE;
DROP ROLE IF EXISTS m15_module; DROP ROLE IF EXISTS m15_owner;
CREATE ROLE m15_owner NOLOGIN; CREATE ROLE m15_module NOLOGIN;
CREATE SCHEMA m15 AUTHORIZATION m15_owner;
GRANT USAGE ON SCHEMA m15 TO m15_module;
SET ROLE m15_owner;

CREATE TABLE m15.zone (id uuid PRIMARY KEY DEFAULT uuidv7(), n int NOT NULL UNIQUE);
INSERT INTO m15.zone (n) SELECT g FROM generate_series(0, 999) g;
CREATE TABLE m15.tag (id uuid PRIMARY KEY DEFAULT uuidv7(), n int NOT NULL UNIQUE, share real NOT NULL);
INSERT INTO m15.tag (n, share)
SELECT g, CASE g WHEN 1 THEN 0.3 WHEN 2 THEN 0.1 WHEN 3 THEN 0.01 WHEN 4 THEN 0.001 ELSE 0.005 END FROM generate_series(1, 40) g;

-- the assets, without their tags: 2 % critical, 8 % high, 15 % medium, 5 % low, 70 % not rated (rank 5)
CREATE TABLE m15.asset_join (
  id uuid PRIMARY KEY DEFAULT uuidv7(),
  zone_id uuid NOT NULL,
  name text NOT NULL,
  asset_type text,
  os_family text,
  owner_unit text,
  lifecycle text NOT NULL DEFAULT 'active',
  criticality_rank smallint NOT NULL DEFAULT 5,
  version int NOT NULL DEFAULT 1
);
INSERT INTO m15.asset_join (zone_id, name, asset_type, os_family, owner_unit, criticality_rank)
SELECT z.id, 'host-' || lpad(g::text, 7, '0'),
       (ARRAY['server','server','server','desktop','desktop','desktop','laptop','laptop','virtual-machine','virtual-machine',
              'switch','router','firewall','load-balancer','iot','other', NULL, NULL, NULL, NULL])[1 + floor(random() * 20)::int],
       (ARRAY['windows','windows','linux','linux','macos','other', NULL])[1 + floor(random() * 7)::int],
       'unit-' || floor(random() * 200)::int,
       CASE WHEN r.c < 0.02 THEN 1 WHEN r.c < 0.10 THEN 2 WHEN r.c < 0.25 THEN 3 WHEN r.c < 0.30 THEN 4 ELSE 5 END
FROM generate_series(1, 300000) g
JOIN LATERAL (SELECT floor(1000 * power(random(), 2) + g * 0)::int AS zi, random() + g * 0 AS c) r ON true
JOIN m15.zone z ON z.n = r.zi;

CREATE TABLE m15.asset_tag_join (
  asset_id uuid NOT NULL,
  tag_id uuid NOT NULL,
  origin text NOT NULL,
  rule_id uuid
);
INSERT INTO m15.asset_tag_join (asset_id, tag_id, origin)
SELECT a.id, t.id, CASE WHEN random() < 0.3 THEN 'manual' ELSE 'rule' END
FROM m15.asset_join a CROSS JOIN m15.tag t
WHERE random() < t.share + a.criticality_rank * 0;  -- names both tables, so it is drawn for every pair

CREATE TABLE m15.asset_arr (LIKE m15.asset_join INCLUDING ALL, tag_ids uuid[] NOT NULL DEFAULT '{}');
INSERT INTO m15.asset_arr
SELECT a.*, coalesce(s.ids, '{}')
FROM m15.asset_join a
LEFT JOIN (SELECT asset_id, array_agg(tag_id ORDER BY tag_id) AS ids FROM m15.asset_tag_join GROUP BY 1) s ON s.asset_id = a.id;
CREATE TABLE m15.asset_json (LIKE m15.asset_join INCLUDING ALL, tag_ids jsonb NOT NULL DEFAULT '[]');
INSERT INTO m15.asset_json SELECT a.id, a.zone_id, a.name, a.asset_type, a.os_family, a.owner_unit, a.lifecycle, a.criticality_rank, a.version, to_jsonb(a.tag_ids) FROM m15.asset_arr a;
CREATE TABLE m15.asset_tag_arr (LIKE m15.asset_tag_join);
INSERT INTO m15.asset_tag_arr SELECT * FROM m15.asset_tag_join;
CREATE TABLE m15.asset_tag_json (LIKE m15.asset_tag_join);
INSERT INTO m15.asset_tag_json SELECT * FROM m15.asset_tag_join;
CREATE TABLE m15.asset_zone (LIKE m15.asset_join INCLUDING ALL, UNIQUE (id, zone_id));
INSERT INTO m15.asset_zone SELECT * FROM m15.asset_join;
CREATE TABLE m15.asset_tag_zone (
  asset_id uuid NOT NULL,
  zone_id uuid NOT NULL,
  tag_id uuid NOT NULL,
  origin text NOT NULL,
  rule_id uuid,
  FOREIGN KEY (asset_id, zone_id) REFERENCES m15.asset_zone (id, zone_id) ON UPDATE CASCADE
);
INSERT INTO m15.asset_tag_zone
SELECT t.asset_id, a.zone_id, t.tag_id, t.origin, t.rule_id FROM m15.asset_tag_join t JOIN m15.asset_join a ON a.id = t.asset_id;

DO $$
DECLARE w text;
BEGIN
  FOREACH w IN ARRAY ARRAY['join', 'arr', 'json', 'zone'] LOOP
    EXECUTE format('CREATE INDEX asset_%1$s_zone_name ON m15.asset_%1$s (zone_id, name, id)', w);
    EXECUTE format('CREATE INDEX asset_%1$s_name ON m15.asset_%1$s (name, id)', w);
    EXECUTE format('CREATE INDEX asset_%1$s_zone_rank ON m15.asset_%1$s (zone_id, criticality_rank, name, id)', w);
    EXECUTE format('CREATE INDEX asset_%1$s_rank ON m15.asset_%1$s (criticality_rank, name, id)', w);
    EXECUTE format('ALTER TABLE m15.asset_%1$s ENABLE ROW LEVEL SECURITY', w);
    EXECUTE format('CREATE POLICY in_scope ON m15.asset_%1$s USING (zone_id = ANY ((SELECT string_to_array(current_setting(''app.zones'', true), '','')::uuid[])::uuid[]))', w);
    IF w <> 'zone' THEN
      EXECUTE format('CREATE INDEX asset_tag_%1$s_tag ON m15.asset_tag_%1$s (tag_id, asset_id)', w);
      EXECUTE format('CREATE UNIQUE INDEX asset_tag_%1$s_asset ON m15.asset_tag_%1$s (asset_id, tag_id, origin)', w);
    END IF;
  END LOOP;
END $$;
CREATE INDEX asset_tag_zone_tag ON m15.asset_tag_zone (tag_id, zone_id, asset_id);
CREATE UNIQUE INDEX asset_tag_zone_asset ON m15.asset_tag_zone (asset_id, tag_id);  -- one pair for an asset and a tag: counting pairs counts assets
ALTER TABLE m15.asset_tag_zone ENABLE ROW LEVEL SECURITY;
CREATE POLICY in_scope ON m15.asset_tag_zone
  USING (zone_id = ANY ((SELECT string_to_array(current_setting('app.zones', true), ',')::uuid[])::uuid[]));
CREATE INDEX asset_arr_tags ON m15.asset_arr USING gin (tag_ids);
CREATE INDEX asset_json_tags ON m15.asset_json USING gin (tag_ids);
GRANT SELECT, INSERT, UPDATE, DELETE ON ALL TABLES IN SCHEMA m15 TO m15_module;

-- scopes: one zone of middling size, 20 and 100 zones around it in the ranking by size, and every zone
CREATE TABLE m15.scope_set (n int PRIMARY KEY, zones text NOT NULL, assets bigint);
WITH sized AS (SELECT z.id AS zone_id, count(a.id) AS c FROM m15.zone z LEFT JOIN m15.asset_join a ON a.zone_id = z.id GROUP BY 1),
     ranked AS (SELECT zone_id, c, row_number() OVER (ORDER BY c DESC, zone_id) AS rn FROM sized)
INSERT INTO m15.scope_set
SELECT 1, string_agg(zone_id::text, ','), sum(c) FROM ranked WHERE rn = 100
UNION ALL SELECT 20, string_agg(zone_id::text, ','), sum(c) FROM ranked WHERE rn BETWEEN 91 AND 110
UNION ALL SELECT 100, string_agg(zone_id::text, ','), sum(c) FROM ranked WHERE rn BETWEEN 51 AND 150
UNION ALL SELECT 1000, string_agg(zone_id::text, ','), sum(c) FROM ranked;

-- 100 starting points for a pass over the assets in the order of their identifiers, the 1,000 assets that follow each
-- of them, and 100 sets of 50 assets anywhere
CREATE TABLE m15.start (b int PRIMARY KEY, after uuid NOT NULL);
INSERT INTO m15.start
SELECT b, id FROM (SELECT id, row_number() OVER (ORDER BY id) AS rn FROM m15.asset_join) s, generate_series(0, 99) b WHERE rn = 1 + b * 2900;
CREATE TABLE m15.thousand (b int PRIMARY KEY, ids uuid[] NOT NULL);
INSERT INTO m15.thousand
SELECT b, array_agg(id ORDER BY id) FROM (SELECT id, row_number() OVER (ORDER BY id) AS rn FROM m15.asset_join) s, generate_series(0, 99) b
WHERE rn BETWEEN 2 + b * 2900 AND 1001 + b * 2900 GROUP BY b;
CREATE TABLE m15.fifty (b int PRIMARY KEY, ids uuid[] NOT NULL);
INSERT INTO m15.fifty
SELECT b, array_agg(id) FROM (SELECT id, (row_number() OVER (ORDER BY random()) - 1) / 50 AS b FROM m15.asset_join) s WHERE b < 100 GROUP BY b;
CREATE TABLE m15.scope_tag AS
SELECT s.n AS zones, t.n AS tag, count(x.asset_id) AS assets
FROM m15.scope_set s CROSS JOIN m15.tag t
LEFT JOIN m15.asset_tag_zone x ON x.tag_id = t.id AND x.zone_id = ANY (string_to_array(s.zones, ',')::uuid[])
WHERE t.n <= 4 GROUP BY 1, 2;
GRANT SELECT ON m15.scope_set, m15.start, m15.thousand, m15.fifty, m15.zone, m15.tag, m15.scope_tag TO m15_module;
RESET ROLE;
VACUUM (ANALYZE) m15.asset_join; VACUUM (ANALYZE) m15.asset_arr; VACUUM (ANALYZE) m15.asset_json;
VACUUM (ANALYZE) m15.asset_tag_join; VACUUM (ANALYZE) m15.asset_tag_arr; VACUUM (ANALYZE) m15.asset_tag_json;
VACUUM (ANALYZE) m15.asset_zone; VACUUM (ANALYZE) m15.asset_tag_zone;
SELECT n AS zones_in_scope, assets FROM m15.scope_set ORDER BY n;
SELECT tag, string_agg(zones || ' zones: ' || assets, ', ' ORDER BY zones) AS assets_that_carry_it FROM m15.scope_tag GROUP BY 1 ORDER BY 1;
SELECT criticality_rank, count(*) FROM m15.asset_join GROUP BY 1 ORDER BY 1;
SELECT relname, pg_size_pretty(pg_relation_size(c.oid)) AS size FROM pg_class c JOIN pg_namespace n ON n.oid = c.relnamespace
WHERE n.nspname = 'm15' AND relname IN ('asset_join', 'asset_arr', 'asset_json', 'asset_arr_tags', 'asset_json_tags', 'asset_tag_join', 'asset_tag_join_tag', 'asset_tag_join_asset', 'asset_tag_zone', 'asset_tag_zone_tag') ORDER BY 1;
