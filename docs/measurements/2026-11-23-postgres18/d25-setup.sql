-- D25 (FEAT-0036): what each fix would lower on each asset, kept. One row for an asset and a fix among its open
-- findings: how many of its findings the fix takes away and how many points the score of the asset would lose.
-- The number depends on the asset alone (every finding that counts for an asset is in the zone of the asset), so it
-- can be kept with the score of the asset and added up over any scope. Asked in d25-run.sh: how big it is, how long
-- the ranking of a scope takes when it is added up from these rows, and what it costs to keep them as assets are
-- worked out again. Runs on the tables of D24 (run d24-run.sh first).
\set ON_ERROR_STOP 1
SET ROLE m16_owner;
DROP TABLE IF EXISTS m16.asset_fix_impact, m16.asset_pick;

CREATE TABLE m16.asset_fix_impact (
  asset_id uuid NOT NULL,
  fix_id uuid NOT NULL,
  zone_id uuid NOT NULL,
  finding_count int NOT NULL,
  lowered smallint NOT NULL,
  criticality_rank smallint NOT NULL,
  PRIMARY KEY (asset_id, fix_id));
ALTER TABLE m16.asset_fix_impact ENABLE ROW LEVEL SECURITY;
CREATE POLICY in_scope ON m16.asset_fix_impact
  USING (zone_id = ANY ((SELECT string_to_array(current_setting('app.zones', true), ',')::uuid[])::uuid[]));
GRANT SELECT ON m16.asset_fix_impact TO m16_module;

-- the assets worked out again in the part about keeping: the same ones each run
CREATE TABLE m16.asset_pick AS
  SELECT asset_id, zone_id, row_number() OVER (ORDER BY md5(asset_id::text)) AS n FROM m16.asset_score;
ALTER TABLE m16.asset_pick ADD PRIMARY KEY (n);
ANALYZE m16.asset_pick;
