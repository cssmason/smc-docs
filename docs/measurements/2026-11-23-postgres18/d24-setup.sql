-- D24 (FEAT-0035, FEAT-0036): fixes. A finding carries the fix that takes it away (upgrade this package, install this
-- patch); one fix takes many findings away. Asked in d24-run.sh: the findings of one fix, the fixes of a scope with
-- how many findings and assets each, and which fix lowers the scores of the assets of a scope the most.
-- Runs on the findings of D21 and the scores of D19 and D20 (run d21-run.sh first).
-- Made up: 7 in 10 weaknesses have a fix (the scanner names a package and the version to reach); the other findings
-- have none. 5,600 fixes, each the fix of 2.5 weaknesses on average.
-- The fix of a finding is kept in a table beside the findings (m16.finding_fix), so that the three million rows of
-- the findings need not be rewritten here. In the design it is a column of the finding, with the same indexes as
-- partial indexes over the open findings that have a fix; a read here pays one more join than it would there.
\set ON_ERROR_STOP 1
SET ROLE m16_owner;
DROP TABLE IF EXISTS m16.remediation, m16.finding_fix, m16.finding_brief;

CREATE TABLE m16.remediation (id uuid PRIMARY KEY, n int NOT NULL UNIQUE, kind text NOT NULL, code text NOT NULL);
INSERT INTO m16.remediation SELECT uuidv7(), g, 'upgrade', 'package-' || g FROM generate_series(0, 7999) g;

CREATE TABLE m16.finding_fix AS
  SELECT d.id AS finding_id, r.id AS fix_id, d.zone_id, d.asset_id, d.weakness_id, d.severity_rank, d.first_seen_at
  FROM m16.finding_detail d
  JOIN m16.weakness w ON w.id = d.weakness_id
  JOIN m16.remediation r ON r.n = w.n % 8000
  WHERE d.state = 'open' AND w.n % 10 < 7;
ALTER TABLE m16.finding_fix ADD PRIMARY KEY (finding_id);
-- the findings of one fix, in the order of the list
CREATE INDEX finding_fix_list ON m16.finding_fix (fix_id, severity_rank, first_seen_at, finding_id, zone_id);
-- the fixes of a zone, with the asset of each finding
CREATE INDEX finding_fix_zone ON m16.finding_fix (zone_id, fix_id, asset_id);
ALTER TABLE m16.finding_fix ENABLE ROW LEVEL SECURITY;
CREATE POLICY in_scope ON m16.finding_fix
  USING (zone_id = ANY ((SELECT string_to_array(current_setting('app.zones', true), ',')::uuid[])::uuid[]));
GRANT SELECT ON m16.remediation, m16.finding_fix TO m16_module;
VACUUM (ANALYZE) m16.finding_fix;
ANALYZE m16.remediation;

-- What the score of an asset needs of each of its open findings, as one index would hold it. In the design this is
-- an index of core.finding over the open findings (zone, asset, and with them the subject, the severity, what an
-- exception does to the score, and the fix); here it is a narrow table with that index, read by index only.
CREATE TABLE m16.finding_brief AS
  SELECT c.zone_id, c.asset_id, c.id AS finding_id, c.subject_id, c.severity, c.score_effect, c.residual_risk, x.fix_id
  FROM m16.core_finding c LEFT JOIN m16.finding_fix x ON x.finding_id = c.id
  WHERE c.state = 'open';
CREATE INDEX finding_brief_zone ON m16.finding_brief (zone_id, asset_id)
  INCLUDE (subject_id, severity, score_effect, residual_risk, fix_id);
ALTER TABLE m16.finding_brief ENABLE ROW LEVEL SECURITY;
CREATE POLICY in_scope ON m16.finding_brief
  USING (zone_id = ANY ((SELECT string_to_array(current_setting('app.zones', true), ',')::uuid[])::uuid[]));
GRANT SELECT ON m16.finding_brief TO m16_module;
VACUUM (ANALYZE) m16.finding_brief;
