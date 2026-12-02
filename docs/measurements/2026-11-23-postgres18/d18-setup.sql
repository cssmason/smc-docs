-- D18 (FEAT-0030): the score of assets. Runs on the data of D16 and D17 (300,000 assets, 3,000,000 findings of 20,000
-- weaknesses, every open finding with its severity); run d17-rules.sh first.
-- Adds what the score of an asset needs besides its findings: the criticality of each asset (two in five have none)
-- and whether its zone faces the internet (one zone in ten), the table of asset scores as the scoring module keeps it
-- (one row for each asset that has an open finding, under the standard policy of zones), and batches of 1,000 assets
-- as a worker would take them from its queue.
-- The events of D17 are not needed here and take 2 GB: they are dropped.
\set ON_ERROR_STOP 1
SET ROLE m16_owner;
TRUNCATE m16.outbox, m16.outbox_delivery;
DROP TABLE IF EXISTS m16.asset_score, m16.asset_pick;
ALTER TABLE m16.asset DROP COLUMN IF EXISTS criticality_rank;
ALTER TABLE m16.zone DROP COLUMN IF EXISTS exposure;
-- 1 critical (2 %), 2 high (8 %), 3 medium (30 %), 4 low (20 %), 5 none (40 %)
ALTER TABLE m16.asset ADD COLUMN criticality_rank smallint NOT NULL DEFAULT 5;
UPDATE m16.asset SET criticality_rank = CASE WHEN n % 50 = 0 THEN 1 WHEN n % 50 < 5 THEN 2 WHEN n % 50 < 20 THEN 3 WHEN n % 50 < 30 THEN 4 ELSE 5 END;
ALTER TABLE m16.zone ADD COLUMN exposure text NOT NULL DEFAULT 'intranet';
UPDATE m16.zone SET exposure = 'internet-facing' WHERE n % 10 = 3;

CREATE TABLE m16.asset_score (
  asset_id uuid PRIMARY KEY,
  zone_id uuid NOT NULL,
  score smallint NOT NULL,
  level_rank smallint NOT NULL,
  base smallint NOT NULL,
  top_score smallint NOT NULL,
  top_severity_rank smallint NOT NULL,
  high_count int NOT NULL,
  open_count int NOT NULL,
  criticality_rank smallint NOT NULL,
  exposure text NOT NULL,
  formula_number int NOT NULL,
  computed_at timestamptz NOT NULL DEFAULT now(),
  created_at timestamptz NOT NULL DEFAULT now(), updated_at timestamptz NOT NULL DEFAULT now(), version int NOT NULL DEFAULT 0
) WITH (fillfactor = 85);
CREATE INDEX asset_score_zone_order ON m16.asset_score (zone_id, score DESC, asset_id);
CREATE INDEX asset_score_order ON m16.asset_score (score DESC, asset_id);
CREATE INDEX asset_score_zone_level ON m16.asset_score (zone_id, level_rank, criticality_rank);
ALTER TABLE m16.asset_score ENABLE ROW LEVEL SECURITY;
CREATE POLICY in_scope ON m16.asset_score
  USING (zone_id = ANY ((SELECT string_to_array(current_setting('app.zones', true), ',')::uuid[])::uuid[]));

-- 100 batches of 1,000 assets anywhere
CREATE TABLE m16.asset_pick (b int PRIMARY KEY, ids uuid[] NOT NULL);
INSERT INTO m16.asset_pick
SELECT b, array_agg(id) FROM (SELECT id, (row_number() OVER (ORDER BY md5(n::text)) - 1) / 1000 AS b FROM m16.asset) s
WHERE b < 100 GROUP BY b;

GRANT SELECT, INSERT, UPDATE, DELETE ON ALL TABLES IN SCHEMA m16 TO m16_module;
RESET ROLE;
VACUUM (ANALYZE) m16.asset; VACUUM (ANALYZE) m16.zone; ANALYZE m16.asset_pick; VACUUM m16.outbox; VACUUM m16.outbox_delivery;
SELECT (SELECT count(*) FROM m16.asset) AS assets,
       (SELECT string_agg(criticality_rank || ': ' || c, ', ' ORDER BY criticality_rank) FROM (SELECT criticality_rank, count(*) c FROM m16.asset GROUP BY 1) t) AS by_criticality,
       (SELECT count(*) FROM m16.zone WHERE exposure = 'internet-facing') AS zones_facing_the_internet;
