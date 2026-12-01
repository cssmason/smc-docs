-- D28 (FEAT-0039): the vulnerability findings of D16 by the criticality of their asset (run d16-run.sh first).
-- 3,000,200 findings on 300,000 assets; an asset has a criticality from 1, the most critical, to 4, or 5 for an
-- asset nobody rated. Two ways to answer "the open findings on assets of this criticality": join the asset when
-- the list is read, or keep a copy of the criticality on every finding. The copy is measured on a narrow table
-- beside the findings (finding_crit), so that the findings of the earlier sets stay as they are.
\set ON_ERROR_STOP 1
SET client_min_messages = warning;
DROP TABLE IF EXISTS m16.asset_crit, m16.finding_crit;
-- the asset as vuln reads it from core. clustered_rank is a second criticality in which the critical assets sit
-- together: every asset of one zone in twenty is critical and no other asset is, as with a data centre.
CREATE TABLE m16.asset_crit AS
SELECT a.id, a.zone_id, a.criticality_rank,
       CASE WHEN z.n % 20 = 7 THEN 1 ELSE greatest(a.criticality_rank, 2) END::smallint AS clustered_rank
FROM m16.asset a JOIN m16.zone z ON z.id = a.zone_id;
ALTER TABLE m16.asset_crit ADD PRIMARY KEY (id);
CREATE INDEX asset_crit_zone ON m16.asset_crit (zone_id, criticality_rank);
CREATE INDEX asset_crit_zone2 ON m16.asset_crit (zone_id, clustered_rank);
CREATE INDEX asset_crit_rank ON m16.asset_crit (criticality_rank);
CREATE INDEX asset_crit_rank2 ON m16.asset_crit (clustered_rank);
-- the copy: what a finding would carry
CREATE TABLE m16.finding_crit AS
SELECT f.id, f.zone_id, f.asset_id, f.state, f.severity_rank, f.first_seen_at, a.criticality_rank AS asset_criticality_rank
FROM m16.finding_detail f JOIN m16.asset a ON a.id = f.asset_id;
ALTER TABLE m16.finding_crit ADD PRIMARY KEY (id);
CREATE INDEX finding_crit_zone ON m16.finding_crit (zone_id, state, asset_criticality_rank, severity_rank, first_seen_at, id);
-- the zone comes last so that the scope is checked without reading the row
CREATE INDEX finding_crit_all ON m16.finding_crit (state, asset_criticality_rank, severity_rank, first_seen_at, id, zone_id);
CREATE INDEX finding_crit_asset ON m16.finding_crit (asset_id);
ALTER TABLE m16.finding_crit ENABLE ROW LEVEL SECURITY;
CREATE POLICY in_scope ON m16.finding_crit
  USING (zone_id = ANY ((SELECT string_to_array(current_setting('app.zones', true), ',')::uuid[])::uuid[]));
GRANT SELECT ON m16.asset_crit, m16.finding_crit TO m16_module;
VACUUM (ANALYZE) m16.asset_crit;
VACUUM (ANALYZE) m16.finding_crit;
