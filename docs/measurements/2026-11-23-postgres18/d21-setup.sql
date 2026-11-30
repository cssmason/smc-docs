-- D21 (FEAT-0033): the list of weaknesses with how many open findings each has in the scope of the caller, and the
-- counts of findings by severity. Runs on the data of D16 to D20 (20,000 weaknesses with their scores, 2,540,000 open
-- findings in 1,000 zones); run d20-run.sh first.
-- The table vuln keeps of its findings is brought in line with core first: the severity the platform gave (D17 gave
-- it to core and left this table at what the scanners reported), the disposition (a column FEAT-0033 adds), and the
-- 9,996 findings later sets resolved in core only.
\set ON_ERROR_STOP 1
SET ROLE m16_owner;
DROP TRIGGER IF EXISTS count_ins ON m16.finding_detail;
DROP TRIGGER IF EXISTS count_upd ON m16.finding_detail;
DROP TRIGGER IF EXISTS total_ins ON m16.finding_detail;
DROP TRIGGER IF EXISTS total_upd ON m16.finding_detail;
DROP TRIGGER IF EXISTS pair_ins ON m16.finding_detail;
DROP TRIGGER IF EXISTS pair_upd ON m16.finding_detail;
ALTER TABLE m16.finding_detail ADD COLUMN IF NOT EXISTS disposition text NOT NULL DEFAULT 'none';
DO $$ DECLARE z record; BEGIN
  FOR z IN SELECT id FROM m16.zone ORDER BY n LOOP
    UPDATE m16.finding_detail d SET severity_rank = s.severity_rank, severity_source = 'scored', disposition = c.disposition
    FROM m16.core_finding c JOIN m16.weakness_score s ON s.weakness_id = c.subject_id
    WHERE d.zone_id = z.id AND d.state = 'open' AND c.zone_id = z.id AND c.state = 'open' AND c.id = d.id
      AND (d.severity_rank, d.disposition) IS DISTINCT FROM (s.severity_rank, c.disposition);
    COMMIT;
  END LOOP;
END $$;
UPDATE m16.finding_detail d SET state = 'resolved', resolution = 'not-seen', resolved_at = now()
  FROM m16.core_finding c WHERE c.id = d.id AND d.state = 'open' AND c.state <> 'open';
-- a scope of one small zone, next to the four of D16: the zone with the fewest open findings
INSERT INTO m16.scope_set (n, zones)
  SELECT 0, (SELECT zone_id::text FROM m16.finding_detail WHERE state = 'open' GROUP BY zone_id ORDER BY count(*), zone_id LIMIT 1)
  ON CONFLICT (n) DO UPDATE SET zones = EXCLUDED.zones;

-- (a) the open findings of a zone by weakness, readable from the index alone
CREATE INDEX IF NOT EXISTS finding_zone_weakness ON m16.finding_detail (zone_id, weakness_id) WHERE state = 'open';
-- (b) the weaknesses in the order of the list
CREATE INDEX IF NOT EXISTS weakness_score_order ON m16.weakness_score (score DESC, weakness_id);

DROP TABLE IF EXISTS m16.weakness_open, m16.zone_weakness, m16.zone_finding_count;
-- (c) one row for each zone and weakness with open findings
CREATE TABLE m16.zone_weakness AS
  SELECT zone_id, weakness_id, count(*)::int AS open_count FROM m16.finding_detail WHERE state = 'open' GROUP BY 1, 2;
ALTER TABLE m16.zone_weakness ADD PRIMARY KEY (zone_id, weakness_id);
CREATE INDEX zone_weakness_by_weakness ON m16.zone_weakness (weakness_id, zone_id) INCLUDE (open_count);
ALTER TABLE m16.zone_weakness ENABLE ROW LEVEL SECURITY;
CREATE POLICY in_scope ON m16.zone_weakness
  USING (zone_id = ANY ((SELECT string_to_array(current_setting('app.zones', true), ',')::uuid[])::uuid[]));
-- (d) one row for each weakness: every zone together, for a caller whose scope is every zone
CREATE TABLE m16.weakness_open AS
  SELECT weakness_id, count(*)::int AS open_count FROM m16.finding_detail WHERE state = 'open' GROUP BY 1;
ALTER TABLE m16.weakness_open ADD PRIMARY KEY (weakness_id);
-- the counts of open findings, kept: one row for each zone, severity and disposition
CREATE TABLE m16.zone_finding_count (
  zone_id uuid NOT NULL, severity_rank smallint NOT NULL, disposition text NOT NULL, open_count integer NOT NULL,
  PRIMARY KEY (zone_id, severity_rank, disposition));
INSERT INTO m16.zone_finding_count
  SELECT zone_id, severity_rank, disposition, count(*) FROM m16.finding_detail WHERE state = 'open' GROUP BY 1, 2, 3;
ALTER TABLE m16.zone_finding_count ENABLE ROW LEVEL SECURITY;
CREATE POLICY in_scope ON m16.zone_finding_count
  USING (zone_id = ANY ((SELECT string_to_array(current_setting('app.zones', true), ',')::uuid[])::uuid[]));

-- Kept by triggers that fire once a statement and see every row it touched. Rows are written in one order, so two
-- statements at once wait for each other and never deadlock.
CREATE OR REPLACE FUNCTION m16.count_findings() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
  IF TG_OP = 'INSERT' THEN
    INSERT INTO m16.zone_finding_count AS t (zone_id, severity_rank, disposition, open_count)
    SELECT zone_id, severity_rank, disposition, count(*) FROM new_rows WHERE state = 'open' GROUP BY 1, 2, 3 ORDER BY 1, 2, 3
    ON CONFLICT (zone_id, severity_rank, disposition) DO UPDATE SET open_count = t.open_count + EXCLUDED.open_count;
  ELSE
    INSERT INTO m16.zone_finding_count AS t (zone_id, severity_rank, disposition, open_count)
    SELECT zone_id, severity_rank, disposition, sum(d) FROM (
      SELECT zone_id, severity_rank, disposition, 1 AS d FROM new_rows WHERE state = 'open'
      UNION ALL SELECT zone_id, severity_rank, disposition, -1 FROM old_rows WHERE state = 'open') x
    GROUP BY 1, 2, 3 HAVING sum(d) <> 0 ORDER BY 1, 2, 3
    ON CONFLICT (zone_id, severity_rank, disposition) DO UPDATE SET open_count = t.open_count + EXCLUDED.open_count;
  END IF;
  RETURN NULL;
END $$;
CREATE OR REPLACE FUNCTION m16.total_findings() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
  IF TG_OP = 'INSERT' THEN
    INSERT INTO m16.weakness_open AS t (weakness_id, open_count)
    SELECT weakness_id, count(*) FROM new_rows WHERE state = 'open' GROUP BY 1 ORDER BY 1
    ON CONFLICT (weakness_id) DO UPDATE SET open_count = t.open_count + EXCLUDED.open_count;
  ELSE
    INSERT INTO m16.weakness_open AS t (weakness_id, open_count)
    SELECT weakness_id, sum(d) FROM (
      SELECT weakness_id, 1 AS d FROM new_rows WHERE state = 'open'
      UNION ALL SELECT weakness_id, -1 FROM old_rows WHERE state = 'open') x
    GROUP BY 1 HAVING sum(d) <> 0 ORDER BY 1
    ON CONFLICT (weakness_id) DO UPDATE SET open_count = t.open_count + EXCLUDED.open_count;
  END IF;
  RETURN NULL;
END $$;
CREATE OR REPLACE FUNCTION m16.pair_findings() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
  IF TG_OP = 'INSERT' THEN
    INSERT INTO m16.zone_weakness AS t (zone_id, weakness_id, open_count)
    SELECT zone_id, weakness_id, count(*) FROM new_rows WHERE state = 'open' GROUP BY 1, 2 ORDER BY 1, 2
    ON CONFLICT (zone_id, weakness_id) DO UPDATE SET open_count = t.open_count + EXCLUDED.open_count;
  ELSE
    INSERT INTO m16.zone_weakness AS t (zone_id, weakness_id, open_count)
    SELECT zone_id, weakness_id, sum(d) FROM (
      SELECT zone_id, weakness_id, 1 AS d FROM new_rows WHERE state = 'open'
      UNION ALL SELECT zone_id, weakness_id, -1 FROM old_rows WHERE state = 'open') x
    GROUP BY 1, 2 HAVING sum(d) <> 0 ORDER BY 1, 2
    ON CONFLICT (zone_id, weakness_id) DO UPDATE SET open_count = t.open_count + EXCLUDED.open_count;
    DELETE FROM m16.zone_weakness t USING (SELECT DISTINCT zone_id, weakness_id FROM old_rows WHERE state = 'open') o
      WHERE t.zone_id = o.zone_id AND t.weakness_id = o.weakness_id AND t.open_count = 0;
  END IF;
  RETURN NULL;
END $$;
CREATE TRIGGER count_ins AFTER INSERT ON m16.finding_detail REFERENCING NEW TABLE AS new_rows
  FOR EACH STATEMENT EXECUTE FUNCTION m16.count_findings();
CREATE TRIGGER count_upd AFTER UPDATE ON m16.finding_detail REFERENCING OLD TABLE AS old_rows NEW TABLE AS new_rows
  FOR EACH STATEMENT EXECUTE FUNCTION m16.count_findings();
CREATE TRIGGER total_ins AFTER INSERT ON m16.finding_detail REFERENCING NEW TABLE AS new_rows
  FOR EACH STATEMENT EXECUTE FUNCTION m16.total_findings();
CREATE TRIGGER total_upd AFTER UPDATE ON m16.finding_detail REFERENCING OLD TABLE AS old_rows NEW TABLE AS new_rows
  FOR EACH STATEMENT EXECUTE FUNCTION m16.total_findings();
CREATE TRIGGER pair_ins AFTER INSERT ON m16.finding_detail REFERENCING NEW TABLE AS new_rows
  FOR EACH STATEMENT EXECUTE FUNCTION m16.pair_findings();
CREATE TRIGGER pair_upd AFTER UPDATE ON m16.finding_detail REFERENCING OLD TABLE AS old_rows NEW TABLE AS new_rows
  FOR EACH STATEMENT EXECUTE FUNCTION m16.pair_findings();
ALTER TABLE m16.finding_detail DISABLE TRIGGER count_ins;
ALTER TABLE m16.finding_detail DISABLE TRIGGER count_upd;
ALTER TABLE m16.finding_detail DISABLE TRIGGER total_ins;
ALTER TABLE m16.finding_detail DISABLE TRIGGER total_upd;
ALTER TABLE m16.finding_detail DISABLE TRIGGER pair_ins;
ALTER TABLE m16.finding_detail DISABLE TRIGGER pair_upd;

GRANT SELECT, INSERT, UPDATE, DELETE ON m16.zone_weakness, m16.zone_finding_count, m16.weakness_open TO m16_module;
RESET ROLE;
VACUUM (ANALYZE) m16.finding_detail;
VACUUM (ANALYZE) m16.zone_weakness;
VACUUM (ANALYZE) m16.zone_finding_count;
VACUUM (ANALYZE) m16.weakness_open;
ANALYZE m16.weakness_score;
