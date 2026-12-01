-- D22 (FEAT-0034): which assets vulnerability scans reach and how long ago: the numbers of coverage, the lists of
-- assets no scan has reached or none lately, and the daily look for findings no scan has confirmed for a long time.
-- Runs on the assets of D16 (300,000 in 1,000 zones) and the findings of D21; run d21-run.sh first.
-- Two ways to hold the facts are set side by side:
--   (J) vuln keeps one row for each asset a scan has reached; the assets themselves stay with core, and a number or
--       a list joins the two;
--   (K) vuln keeps one row for every asset in use, scanned or not, with a copy of its type;
--   (R) the numbers are worked out by (J) now and then and kept, one row for each zone, type and criticality; the
--       lists stay with (J).
-- And the findings a daily job ended because no scan confirmed them for 90 days: listed and counted through an index
-- that holds only them.
-- Made up: 5 in 100 assets retired; of those in use 8 in 100 never scanned, 85 scanned in the last 30 days, 5 between
-- 30 and 90 days ago, 2 longer ago; 6 in 10 of the scanned ones by a scan that logged in.
\set ON_ERROR_STOP 1
SET ROLE m16_owner;
DROP INDEX IF EXISTS m16.finding_not_confirmed;
DO $$ BEGIN
  IF to_regclass('m16.lapsed_was') IS NOT NULL THEN   -- a run that stopped half way: put the reasons back first
    UPDATE m16.finding_detail d SET resolution = w.resolution FROM m16.lapsed_was w WHERE d.id = w.id;
  END IF;
END $$;
DROP TABLE IF EXISTS m16.cov_asset, m16.asset_scan, m16.asset_coverage, m16.scan_batch, m16.zone_scan_coverage, m16.lapsed_was;
-- what core holds of an asset, as far as coverage needs it
CREATE TABLE m16.cov_asset AS
  SELECT a.id, a.zone_id, a.criticality_rank, 'asset-' || a.n AS name,
         (ARRAY['server','server','server','server','workstation','workstation','workstation','network-device',
                'cloud-instance','other'])[1 + abs(hashtext(a.id::text)) % 10] AS asset_type,
         CASE WHEN abs(hashtext('l' || a.id::text)) % 20 = 0 THEN 'retired' ELSE 'in-use' END AS lifecycle
  FROM m16.asset a;
ALTER TABLE m16.cov_asset ADD PRIMARY KEY (id);
ALTER TABLE m16.cov_asset ADD UNIQUE (id, zone_id);
CREATE INDEX cov_asset_zone_type ON m16.cov_asset (zone_id, asset_type);
ALTER TABLE m16.cov_asset ENABLE ROW LEVEL SECURITY;
CREATE POLICY in_scope ON m16.cov_asset
  USING (zone_id = ANY ((SELECT string_to_array(current_setting('app.zones', true), ',')::uuid[])::uuid[]));

-- (J) one row for each asset a scan has reached
CREATE TABLE m16.asset_scan AS
  SELECT a.id AS asset_id, a.zone_id,
         now() - (CASE WHEN r < 85 THEN (h % 30) * interval '1 day' + (h % 86400) * interval '1 second'
                       WHEN r < 90 THEN (30 + h % 60) * interval '1 day'
                       ELSE (90 + h % 300) * interval '1 day' END) AS last_scanned_at,
         CASE WHEN h % 10 < 6 THEN now() - (CASE WHEN r < 85 THEN (h % 30) * interval '1 day' + (h % 86400) * interval '1 second'
                       WHEN r < 90 THEN (30 + h % 60) * interval '1 day'
                       ELSE (90 + h % 300) * interval '1 day' END) - (h % 3) * interval '20 days' END AS last_authenticated_scan_at
  FROM (SELECT id, zone_id, abs(hashtext('s' || id::text)) AS h, abs(hashtext('r' || id::text)) % 100 AS r FROM m16.cov_asset) a
  WHERE a.r < 92;
ALTER TABLE m16.asset_scan ADD PRIMARY KEY (asset_id);
ALTER TABLE m16.asset_scan ALTER COLUMN last_scanned_at SET NOT NULL;
ALTER TABLE m16.asset_scan ADD FOREIGN KEY (asset_id, zone_id) REFERENCES m16.cov_asset (id, zone_id) ON UPDATE CASCADE;
CREATE INDEX asset_scan_zone_time ON m16.asset_scan (zone_id, last_scanned_at, asset_id);
ALTER TABLE m16.asset_scan ENABLE ROW LEVEL SECURITY;
CREATE POLICY in_scope ON m16.asset_scan
  USING (zone_id = ANY ((SELECT string_to_array(current_setting('app.zones', true), ',')::uuid[])::uuid[]));

-- (K) one row for every asset in use, with a copy of its type
CREATE TABLE m16.asset_coverage AS
  SELECT a.id AS asset_id, a.zone_id, a.asset_type, a.criticality_rank, s.last_scanned_at, s.last_authenticated_scan_at
  FROM m16.cov_asset a LEFT JOIN m16.asset_scan s ON s.asset_id = a.id WHERE a.lifecycle = 'in-use';
ALTER TABLE m16.asset_coverage ADD PRIMARY KEY (asset_id);
CREATE INDEX asset_coverage_numbers ON m16.asset_coverage (zone_id, asset_type, last_scanned_at, last_authenticated_scan_at);
CREATE INDEX asset_coverage_never ON m16.asset_coverage (zone_id, asset_id) WHERE last_scanned_at IS NULL;
CREATE INDEX asset_coverage_zone_time ON m16.asset_coverage (zone_id, last_scanned_at, asset_id) WHERE last_scanned_at IS NOT NULL;
ALTER TABLE m16.asset_coverage ENABLE ROW LEVEL SECURITY;
CREATE POLICY in_scope ON m16.asset_coverage
  USING (zone_id = ANY ((SELECT string_to_array(current_setting('app.zones', true), ',')::uuid[])::uuid[]));

-- (R) the numbers kept: what (J) gives for every zone, by type and criticality
CREATE TABLE m16.zone_scan_coverage (
  zone_id uuid NOT NULL, asset_type text NOT NULL, criticality_rank smallint NOT NULL,
  in_use integer NOT NULL, scanned integer NOT NULL, logged_in integer NOT NULL, longer_ago integer NOT NULL, never integer NOT NULL,
  PRIMARY KEY (zone_id, asset_type, criticality_rank));
ALTER TABLE m16.zone_scan_coverage ENABLE ROW LEVEL SECURITY;
CREATE POLICY in_scope ON m16.zone_scan_coverage
  USING (zone_id = ANY ((SELECT string_to_array(current_setting('app.zones', true), ',')::uuid[])::uuid[]));

-- the findings ended for want of a confirmation: 60,000 of the resolved ones take that reason for this run (their own
-- reason is kept beside and put back at the end), and an index that holds only them
CREATE TABLE m16.lapsed_was AS
  SELECT id, resolution FROM m16.finding_detail WHERE state = 'resolved' AND abs(hashtext('n' || id::text)) % 7 = 0 LIMIT 60000;
ALTER TABLE m16.lapsed_was ADD PRIMARY KEY (id);
UPDATE m16.finding_detail d SET resolution = 'not-confirmed' FROM m16.lapsed_was w WHERE d.id = w.id;
CREATE INDEX finding_not_confirmed ON m16.finding_detail (zone_id, severity_rank, first_seen_at, id) WHERE resolution = 'not-confirmed';

-- a batch of scan results: 10,000 assets that were scanned before are scanned again
CREATE TABLE m16.scan_batch AS
  SELECT asset_id, zone_id FROM m16.asset_scan WHERE abs(hashtext('b' || asset_id::text)) % 28 = 0 LIMIT 10000;

GRANT SELECT ON m16.cov_asset, m16.asset_scan, m16.asset_coverage, m16.scan_batch, m16.zone_scan_coverage TO m16_module;
RESET ROLE;
VACUUM (ANALYZE) m16.cov_asset;
VACUUM (ANALYZE) m16.asset_scan;
VACUUM (ANALYZE) m16.asset_coverage;
ANALYZE m16.scan_batch;
VACUUM (ANALYZE) m16.finding_detail;
