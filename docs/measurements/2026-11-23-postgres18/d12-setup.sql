-- D12 (FEAT-0015): the compliance rate. Counting 1,200,000 results when asked takes too long for a caller with
-- many zones, so the counts are kept: one row for a zone and a control, six counts. The row is written by a trigger
-- on the results and by nothing else: the account of the module may only read it.
-- Runs on top of d11-setup.sql (schema m9). Adds a tree to the 400 zones, 5 frameworks with 100 requirements each,
-- the kept counts with their trigger, and a second set of kept counts at 950 zones by 300 controls.
\set ON_ERROR_STOP 1
SET ROLE m9_owner;

-- the zones as a tree, four deep: 2, 8, 30, then the 360 that hold devices
ALTER TABLE m9.zone ADD COLUMN parent_id uuid REFERENCES m9.zone (id), ADD COLUMN environment text, ADD COLUMN name text;
UPDATE m9.zone z SET name = 'zone-' || lpad(z.n::text, 3, '0'),
  parent_id = (SELECT p.id FROM m9.zone p WHERE p.n = CASE WHEN z.n < 2 THEN NULL WHEN z.n < 10 THEN z.n % 2 WHEN z.n < 40 THEN 2 + z.n % 8 ELSE 10 + z.n % 30 END),
  environment = CASE (CASE WHEN z.n < 2 THEN NULL WHEN z.n < 10 THEN z.n - 2 WHEN z.n < 40 THEN z.n % 8 ELSE (10 + z.n % 30) % 8 END)
    WHEN 5 THEN 'cloud' WHEN 6 THEN 'cloud' WHEN 7 THEN 'ot' ELSE 'on-premises' END;
CREATE INDEX zone_parent_id_idx ON m9.zone (parent_id);

-- frameworks: 5, each with 10 groups of 9 requirements; controls are mapped to the requirements at the bottom
CREATE TABLE m9.framework (id uuid PRIMARY KEY DEFAULT uuidv7(), n int NOT NULL UNIQUE);
INSERT INTO m9.framework (n) SELECT g FROM generate_series(1, 5) g;
CREATE TABLE m9.requirement (id uuid PRIMARY KEY DEFAULT uuidv7(), framework_id uuid NOT NULL REFERENCES m9.framework (id),
  parent_id uuid REFERENCES m9.requirement (id), g int NOT NULL, leaf int);
INSERT INTO m9.requirement (framework_id, g) SELECT f.id, g FROM m9.framework f CROSS JOIN generate_series(0, 9) g;
INSERT INTO m9.requirement (framework_id, parent_id, g, leaf)
SELECT p.framework_id, p.id, p.g, l FROM m9.requirement p CROSS JOIN generate_series(0, 8) l WHERE p.leaf IS NULL;
CREATE INDEX requirement_parent_id_idx ON m9.requirement (parent_id);
CREATE INDEX requirement_framework_id_idx ON m9.requirement (framework_id);
CREATE TABLE m9.mapping (control_id uuid NOT NULL, requirement_id uuid NOT NULL REFERENCES m9.requirement (id), PRIMARY KEY (control_id, requirement_id));
CREATE INDEX mapping_requirement_id_idx ON m9.mapping (requirement_id);
-- one control in ten is mapped to nothing; the others twice into the first framework, half of them into the second,
-- a third into the third; the last two frameworks have no control
INSERT INTO m9.mapping
SELECT DISTINCT c.id, r.id FROM m9.control c JOIN m9.framework f ON f.n <= 3
JOIN m9.requirement r ON r.framework_id = f.id AND r.leaf IS NOT NULL
WHERE c.n % 10 <> 9 AND (
  (f.n = 1 AND r.g * 9 + r.leaf IN (c.n % 90, (c.n * 7) % 90)) OR
  (f.n = 2 AND c.n % 2 = 0 AND r.g * 9 + r.leaf = c.n % 90) OR
  (f.n = 3 AND c.n % 3 = 0 AND r.g * 9 + r.leaf = (c.n * 11) % 90));

-- The kept counts: what the results of a zone and a control add up to, results that only observe apart.
-- Type and severity are the ones the results carry, so a count from here and the list filtered the same way agree
-- at every moment, also while a control that changed is being evaluated again.
CREATE TABLE m9.evaluation_result_facet (
  zone_id uuid NOT NULL,
  control_id uuid NOT NULL,
  rule_type text NOT NULL,
  severity_rank smallint NOT NULL,
  pass_count integer NOT NULL DEFAULT 0 CHECK (pass_count >= 0),
  fail_count integer NOT NULL DEFAULT 0 CHECK (fail_count >= 0),
  error_count integer NOT NULL DEFAULT 0 CHECK (error_count >= 0),
  observed_pass_count integer NOT NULL DEFAULT 0 CHECK (observed_pass_count >= 0),
  observed_fail_count integer NOT NULL DEFAULT 0 CHECK (observed_fail_count >= 0),
  observed_error_count integer NOT NULL DEFAULT 0 CHECK (observed_error_count >= 0),
  PRIMARY KEY (zone_id, control_id, rule_type, severity_rank)
);
CREATE INDEX evaluation_result_facet_control_id_idx ON m9.evaluation_result_facet (control_id);
ALTER TABLE m9.evaluation_result_facet ENABLE ROW LEVEL SECURITY;
CREATE POLICY in_scope ON m9.evaluation_result_facet
  USING (zone_id = ANY ((SELECT string_to_array(current_setting('app.zones', true), ',')::uuid[])::uuid[]));
-- d11-setup.sql granted the module everything on every table of the schema that existed then; this one came later
GRANT SELECT ON m9.evaluation_result_facet TO m9_module;

CREATE TYPE m9.evaluation_result_facet_delta AS (zone_id uuid, control_id uuid, rule_type text, severity_rank smallint,
  pass_delta integer, fail_delta integer, error_delta integer,
  observed_pass_delta integer, observed_fail_delta integer, observed_error_delta integer);

-- One function for the three kinds of statement. It adds what the statement put in and takes away what it took out,
-- a zone and a control at a time; a statement that changes nothing the counts depend on writes nothing.
-- Before it touches a row it takes a lock for each zone concerned, the zones in order: transactions that change
-- results of the same zone queue for the zone, and none waits for a row another holds.
-- The function runs as the owner of the table, so the counts are right whoever writes a result.
CREATE FUNCTION m9.evaluation_result_facet_sync() RETURNS trigger
LANGUAGE plpgsql SECURITY DEFINER SET search_path = pg_catalog AS $$
DECLARE
  delta m9.evaluation_result_facet_delta[];
  k integer;
BEGIN
  IF TG_OP = 'INSERT' THEN
    SELECT array_agg(ROW(zone_id, control_id, rule_type, severity_rank, p, f, e, op, ofl, oe)::m9.evaluation_result_facet_delta) INTO delta
    FROM (SELECT zone_id, control_id, rule_type, severity_rank,
        (count(*) FILTER (WHERE outcome = 'pass' AND NOT is_observed))::integer AS p,
        (count(*) FILTER (WHERE outcome = 'fail' AND NOT is_observed))::integer AS f,
        (count(*) FILTER (WHERE outcome = 'error' AND NOT is_observed))::integer AS e,
        (count(*) FILTER (WHERE outcome = 'pass' AND is_observed))::integer AS op,
        (count(*) FILTER (WHERE outcome = 'fail' AND is_observed))::integer AS ofl,
        (count(*) FILTER (WHERE outcome = 'error' AND is_observed))::integer AS oe
      FROM new_rows GROUP BY 1, 2, 3, 4) d;
  ELSIF TG_OP = 'DELETE' THEN
    SELECT array_agg(ROW(zone_id, control_id, rule_type, severity_rank, p, f, e, op, ofl, oe)::m9.evaluation_result_facet_delta) INTO delta
    FROM (SELECT zone_id, control_id, rule_type, severity_rank,
        -(count(*) FILTER (WHERE outcome = 'pass' AND NOT is_observed))::integer AS p,
        -(count(*) FILTER (WHERE outcome = 'fail' AND NOT is_observed))::integer AS f,
        -(count(*) FILTER (WHERE outcome = 'error' AND NOT is_observed))::integer AS e,
        -(count(*) FILTER (WHERE outcome = 'pass' AND is_observed))::integer AS op,
        -(count(*) FILTER (WHERE outcome = 'fail' AND is_observed))::integer AS ofl,
        -(count(*) FILTER (WHERE outcome = 'error' AND is_observed))::integer AS oe
      FROM old_rows GROUP BY 1, 2, 3, 4) d;
  ELSE
    SELECT array_agg(ROW(zone_id, control_id, rule_type, severity_rank, p, f, e, op, ofl, oe)::m9.evaluation_result_facet_delta) INTO delta
    FROM (SELECT zone_id, control_id, rule_type, severity_rank,
        coalesce(sum(s) FILTER (WHERE outcome = 'pass' AND NOT is_observed), 0)::integer AS p,
        coalesce(sum(s) FILTER (WHERE outcome = 'fail' AND NOT is_observed), 0)::integer AS f,
        coalesce(sum(s) FILTER (WHERE outcome = 'error' AND NOT is_observed), 0)::integer AS e,
        coalesce(sum(s) FILTER (WHERE outcome = 'pass' AND is_observed), 0)::integer AS op,
        coalesce(sum(s) FILTER (WHERE outcome = 'fail' AND is_observed), 0)::integer AS ofl,
        coalesce(sum(s) FILTER (WHERE outcome = 'error' AND is_observed), 0)::integer AS oe
      FROM (SELECT 1 AS s, zone_id, control_id, rule_type, severity_rank, outcome, is_observed FROM new_rows
            UNION ALL
            SELECT -1, zone_id, control_id, rule_type, severity_rank, outcome, is_observed FROM old_rows) both_sides
      GROUP BY 1, 2, 3, 4) d
    WHERE p <> 0 OR f <> 0 OR e <> 0 OR op <> 0 OR ofl <> 0 OR oe <> 0;
  END IF;
  IF delta IS NULL THEN
    RETURN NULL;
  END IF;
  FOR k IN SELECT DISTINCT hashtext(d.zone_id::text) FROM unnest(delta) d ORDER BY 1 LOOP
    PERFORM pg_advisory_xact_lock(7015, k);
  END LOOP;
  INSERT INTO m9.evaluation_result_facet (zone_id, control_id, rule_type, severity_rank)
  SELECT d.zone_id, d.control_id, d.rule_type, d.severity_rank FROM unnest(delta) d
  ON CONFLICT DO NOTHING;
  UPDATE m9.evaluation_result_facet f SET
    pass_count = f.pass_count + d.pass_delta, fail_count = f.fail_count + d.fail_delta, error_count = f.error_count + d.error_delta,
    observed_pass_count = f.observed_pass_count + d.observed_pass_delta,
    observed_fail_count = f.observed_fail_count + d.observed_fail_delta,
    observed_error_count = f.observed_error_count + d.observed_error_delta
  FROM unnest(delta) d
  WHERE f.zone_id = d.zone_id AND f.control_id = d.control_id AND f.rule_type = d.rule_type AND f.severity_rank = d.severity_rank;
  DELETE FROM m9.evaluation_result_facet f USING unnest(delta) d
  WHERE f.zone_id = d.zone_id AND f.control_id = d.control_id AND f.rule_type = d.rule_type AND f.severity_rank = d.severity_rank
    AND f.pass_count = 0 AND f.fail_count = 0 AND f.error_count = 0
    AND f.observed_pass_count = 0 AND f.observed_fail_count = 0 AND f.observed_error_count = 0;
  RETURN NULL;
END $$;
CREATE TRIGGER evaluation_result_facet_insert AFTER INSERT ON m9.evaluation_result
  REFERENCING NEW TABLE AS new_rows FOR EACH STATEMENT EXECUTE FUNCTION m9.evaluation_result_facet_sync();
CREATE TRIGGER evaluation_result_facet_update AFTER UPDATE ON m9.evaluation_result
  REFERENCING OLD TABLE AS old_rows NEW TABLE AS new_rows FOR EACH STATEMENT EXECUTE FUNCTION m9.evaluation_result_facet_sync();
CREATE TRIGGER evaluation_result_facet_delete AFTER DELETE ON m9.evaluation_result
  REFERENCING OLD TABLE AS old_rows FOR EACH STATEMENT EXECUTE FUNCTION m9.evaluation_result_facet_sync();

-- Counts the results of one zone again and puts the kept counts right when they differ. Answers how many rows
-- differed, which is 0 as long as nothing wrote around the trigger.
CREATE FUNCTION m9.evaluation_result_facet_rebuild(zone uuid) RETURNS integer
LANGUAGE plpgsql SECURITY DEFINER SET search_path = pg_catalog AS $$
DECLARE
  differing integer;
BEGIN
  PERFORM pg_advisory_xact_lock(7015, hashtext(zone::text));
  WITH fresh AS MATERIALIZED (
    SELECT zone_id, control_id, rule_type, severity_rank,
      (count(*) FILTER (WHERE outcome = 'pass' AND NOT is_observed))::integer AS pass_count,
      (count(*) FILTER (WHERE outcome = 'fail' AND NOT is_observed))::integer AS fail_count,
      (count(*) FILTER (WHERE outcome = 'error' AND NOT is_observed))::integer AS error_count,
      (count(*) FILTER (WHERE outcome = 'pass' AND is_observed))::integer AS observed_pass_count,
      (count(*) FILTER (WHERE outcome = 'fail' AND is_observed))::integer AS observed_fail_count,
      (count(*) FILTER (WHERE outcome = 'error' AND is_observed))::integer AS observed_error_count
    FROM m9.evaluation_result WHERE zone_id = zone GROUP BY 1, 2, 3, 4),
  kept AS MATERIALIZED (SELECT * FROM m9.evaluation_result_facet WHERE zone_id = zone)
  SELECT count(*) INTO differing FROM (
    (SELECT * FROM fresh EXCEPT SELECT * FROM kept) UNION ALL (SELECT * FROM kept EXCEPT SELECT * FROM fresh)) d;
  IF differing > 0 THEN
    DELETE FROM m9.evaluation_result_facet WHERE zone_id = zone;
    INSERT INTO m9.evaluation_result_facet
    SELECT zone_id, control_id, rule_type, severity_rank,
      count(*) FILTER (WHERE outcome = 'pass' AND NOT is_observed), count(*) FILTER (WHERE outcome = 'fail' AND NOT is_observed),
      count(*) FILTER (WHERE outcome = 'error' AND NOT is_observed), count(*) FILTER (WHERE outcome = 'pass' AND is_observed),
      count(*) FILTER (WHERE outcome = 'fail' AND is_observed), count(*) FILTER (WHERE outcome = 'error' AND is_observed)
    FROM m9.evaluation_result WHERE zone_id = zone GROUP BY 1, 2, 3, 4;
  END IF;
  RETURN differing;
END $$;
REVOKE ALL ON FUNCTION m9.evaluation_result_facet_rebuild(uuid) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION m9.evaluation_result_facet_rebuild(uuid) TO m9_module;

-- the results that are there already
INSERT INTO m9.evaluation_result_facet
SELECT zone_id, control_id, rule_type, severity_rank,
  count(*) FILTER (WHERE outcome = 'pass' AND NOT is_observed), count(*) FILTER (WHERE outcome = 'fail' AND NOT is_observed),
  count(*) FILTER (WHERE outcome = 'error' AND NOT is_observed), count(*) FILTER (WHERE outcome = 'pass' AND is_observed),
  count(*) FILTER (WHERE outcome = 'fail' AND is_observed), count(*) FILTER (WHERE outcome = 'error' AND is_observed)
FROM m9.evaluation_result GROUP BY 1, 2, 3, 4;

-- The same counts at the size they are planned for: 1,000 zones (950 with devices) and 300 controls, 285,000 rows.
-- No results behind them; the numbers are made up, the shape is what is measured.
CREATE TABLE m9.zone_big (id uuid PRIMARY KEY DEFAULT uuidv7(), n int NOT NULL UNIQUE, parent_id uuid, environment text, name text);
INSERT INTO m9.zone_big (n, name) SELECT g, 'zone-' || lpad(g::text, 4, '0') FROM generate_series(0, 999) g;
UPDATE m9.zone_big z SET
  parent_id = (SELECT p.id FROM m9.zone_big p WHERE p.n = CASE WHEN z.n < 2 THEN NULL WHEN z.n < 10 THEN z.n % 2 WHEN z.n < 50 THEN 2 + z.n % 8 ELSE 10 + z.n % 40 END),
  environment = CASE (CASE WHEN z.n < 2 THEN NULL WHEN z.n < 10 THEN z.n - 2 WHEN z.n < 50 THEN z.n % 8 ELSE (10 + z.n % 40) % 8 END)
    WHEN 5 THEN 'cloud' WHEN 6 THEN 'cloud' WHEN 7 THEN 'ot' ELSE 'on-premises' END;
CREATE INDEX zone_big_parent_id_idx ON m9.zone_big (parent_id);
CREATE TABLE m9.control_big (id uuid PRIMARY KEY DEFAULT uuidv7(), n int NOT NULL UNIQUE, code text NOT NULL UNIQUE,
  severity_rank smallint NOT NULL, rule_type text NOT NULL);
INSERT INTO m9.control_big (n, code, severity_rank, rule_type)
SELECT g, 'GR-' || lpad(g::text, 4, '0'), 1 + g % 4, CASE g % 3 WHEN 0 THEN 'fw' WHEN 1 THEN 'acl' ELSE 'cfg' END FROM generate_series(1, 300) g;
CREATE TABLE m9.mapping_big (control_id uuid NOT NULL, requirement_id uuid NOT NULL, PRIMARY KEY (control_id, requirement_id));
INSERT INTO m9.mapping_big
SELECT DISTINCT c.id, r.id FROM m9.control_big c JOIN m9.framework f ON f.n <= 3
JOIN m9.requirement r ON r.framework_id = f.id AND r.leaf IS NOT NULL
WHERE c.n % 10 <> 9 AND (
  (f.n = 1 AND r.g * 9 + r.leaf IN (c.n % 90, (c.n * 7) % 90)) OR
  (f.n = 2 AND c.n % 2 = 0 AND r.g * 9 + r.leaf = c.n % 90) OR
  (f.n = 3 AND c.n % 3 = 0 AND r.g * 9 + r.leaf = (c.n * 11) % 90));
CREATE TABLE m9.facet_big (LIKE m9.evaluation_result_facet INCLUDING DEFAULTS INCLUDING CONSTRAINTS,
  PRIMARY KEY (zone_id, control_id, rule_type, severity_rank));
INSERT INTO m9.facet_big (zone_id, control_id, rule_type, severity_rank, pass_count, fail_count, error_count, observed_fail_count)
SELECT z.id, c.id, c.rule_type, c.severity_rank, 20 + (z.n * 31 + c.n * 17) % 30, (z.n * 13 + c.n * 7) % 5,
  CASE WHEN (z.n + c.n) % 20 = 0 THEN 2 ELSE 0 END, CASE WHEN c.n % 25 = 0 THEN 3 ELSE 0 END
FROM m9.zone_big z CROSS JOIN m9.control_big c WHERE z.n >= 50;
CREATE INDEX facet_big_control_id_idx ON m9.facet_big (control_id);
ALTER TABLE m9.facet_big ENABLE ROW LEVEL SECURITY;
CREATE POLICY in_scope ON m9.facet_big
  USING (zone_id = ANY ((SELECT string_to_array(current_setting('app.zones', true), ',')::uuid[])::uuid[]));
GRANT SELECT ON m9.facet_big, m9.zone_big, m9.control_big, m9.mapping_big, m9.framework, m9.requirement, m9.mapping TO m9_module;
CREATE TABLE m9.caller_big (name text PRIMARY KEY, zones text NOT NULL);
INSERT INTO m9.caller_big VALUES
  ('one',     (SELECT id::text FROM m9.zone_big WHERE n = 50)),
  ('twenty',  (SELECT string_agg(id::text, ',') FROM m9.zone_big WHERE n BETWEEN 50 AND 69)),
  ('hundred', (SELECT string_agg(id::text, ',') FROM m9.zone_big WHERE n BETWEEN 50 AND 149)),
  ('all',     (SELECT string_agg(id::text, ',') FROM m9.zone_big));
GRANT SELECT ON m9.caller_big TO m9_module;
RESET ROLE;
ANALYZE m9.zone; ANALYZE m9.framework; ANALYZE m9.requirement; ANALYZE m9.mapping; ANALYZE m9.evaluation_result_facet;
ANALYZE m9.zone_big; ANALYZE m9.control_big; ANALYZE m9.mapping_big; ANALYZE m9.facet_big;
