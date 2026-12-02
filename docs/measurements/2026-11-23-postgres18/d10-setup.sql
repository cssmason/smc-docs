-- D10 (FEAT-0011): the rules zones set for controls. A caller reads the rules of the zones in their scope and of
-- the zones above those: what is set above holds for them too. The table keeps the usual policy (zone in scope);
-- the rows above come from one SECURITY DEFINER function that spells the scope out itself (DC-17, DC-19).
-- 400 zones in three levels (4, 36, 360), 300 controls, a rule for one zone in ten: 12,000 rules.
\set ON_ERROR_STOP 1
DROP SCHEMA IF EXISTS m8 CASCADE;
DROP ROLE IF EXISTS m8_module; DROP ROLE IF EXISTS m8_owner;
CREATE ROLE m8_owner NOLOGIN; CREATE ROLE m8_module NOLOGIN;
CREATE SCHEMA m8 AUTHORIZATION m8_owner;
GRANT USAGE ON SCHEMA m8 TO m8_module;
SET ROLE m8_owner;

CREATE TABLE m8.zone (id uuid PRIMARY KEY DEFAULT uuidv7(), n int NOT NULL UNIQUE, parent_id uuid REFERENCES m8.zone (id));
INSERT INTO m8.zone (n) SELECT g FROM generate_series(0, 3) g;                                                   -- roots 0..3
INSERT INTO m8.zone (n, parent_id) SELECT 4 + g, (SELECT id FROM m8.zone WHERE n = g / 9) FROM generate_series(0, 35) g;      -- 4..39
INSERT INTO m8.zone (n, parent_id) SELECT 40 + g, (SELECT id FROM m8.zone WHERE n = 4 + g / 10) FROM generate_series(0, 359) g; -- 40..399

CREATE TABLE m8.control (id uuid PRIMARY KEY DEFAULT uuidv7(), code text NOT NULL UNIQUE, version integer NOT NULL DEFAULT 0);
INSERT INTO m8.control (code) SELECT 'GR-CFG-' || lpad(g::text, 3, '0') FROM generate_series(1, 300) g;

CREATE TABLE m8.zone_rule (
  id uuid PRIMARY KEY DEFAULT uuidv7(),
  control_id uuid NOT NULL REFERENCES m8.control (id),
  zone_id uuid NOT NULL,
  is_bound boolean NOT NULL,
  parameter_values jsonb NOT NULL DEFAULT '{}',
  CONSTRAINT zone_rule_control_id_zone_id_key UNIQUE (control_id, zone_id)
);
INSERT INTO m8.zone_rule (control_id, zone_id, is_bound, parameter_values)
SELECT c.id, z.id, (z.n + c.n) % 3 = 0, jsonb_build_object('minLength', jsonb_build_object('integerValue', 8 + (z.n + c.n) % 9))
FROM (SELECT id, row_number() OVER (ORDER BY code) AS n FROM m8.control) c
JOIN m8.zone z ON (z.n + c.n * 7) % 10 = 0;
CREATE INDEX zone_rule_zone_id_idx ON m8.zone_rule (zone_id);

ALTER TABLE m8.zone_rule ENABLE ROW LEVEL SECURITY;
CREATE POLICY in_scope ON m8.zone_rule
  USING (zone_id = ANY ((SELECT string_to_array(current_setting('app.zones', true), ',')::uuid[])::uuid[]));

-- the rows a caller may read: in scope, or above a zone in scope. Runs as the owner, so the policy does not
-- apply to it; it spells the scope out itself. No scope, no rows.
CREATE FUNCTION m8.zone_rule_in_sight(p_control_id uuid DEFAULT NULL, p_zone_ids uuid[] DEFAULT NULL)
RETURNS SETOF m8.zone_rule
LANGUAGE sql STABLE SECURITY DEFINER
SET search_path = pg_catalog, pg_temp
AS $$
  WITH RECURSIVE scope AS (
    SELECT unnest(string_to_array(nullif(current_setting('app.zones', true), ''), ',')::uuid[]) AS id
  ), sight AS (
    SELECT z.id, z.parent_id FROM m8.zone z JOIN scope s ON s.id = z.id
    UNION
    SELECT p.id, p.parent_id FROM m8.zone p JOIN sight c ON c.parent_id = p.id
  )
  SELECT r.* FROM m8.zone_rule r
  WHERE r.zone_id IN (SELECT id FROM sight)
    AND (p_control_id IS NULL OR r.control_id = p_control_id)
    AND (p_zone_ids IS NULL OR r.zone_id = ANY (p_zone_ids))
$$;
REVOKE ALL ON FUNCTION m8.zone_rule_in_sight(uuid, uuid[]) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION m8.zone_rule_in_sight(uuid, uuid[]) TO m8_module;

-- a change: who wrote it comes from the transaction, nobody decides their own, one waits per control
CREATE TABLE m8.control_change (
  id uuid PRIMARY KEY DEFAULT uuidv7(),
  control_id uuid REFERENCES m8.control (id),
  code text,
  state text NOT NULL DEFAULT 'draft' CHECK (state IN ('draft', 'proposed', 'approved', 'rejected')),
  created_by text NOT NULL DEFAULT current_setting('app.actor', true) CHECK (created_by <> ''),
  decided_by text,
  CONSTRAINT control_change_decided_by_check CHECK (decided_by IS DISTINCT FROM created_by),
  CONSTRAINT control_change_target_check CHECK ((control_id IS NULL) <> (code IS NULL))
);
CREATE UNIQUE INDEX control_change_proposed_control_key ON m8.control_change (control_id) WHERE state = 'proposed';
CREATE UNIQUE INDEX control_change_proposed_code_key ON m8.control_change (code) WHERE state = 'proposed';

-- the zone rules a change carries: the usual policy; they go when their change goes
CREATE TABLE m8.control_change_zone_rule (
  id uuid PRIMARY KEY DEFAULT uuidv7(),
  change_id uuid NOT NULL REFERENCES m8.control_change (id) ON DELETE CASCADE,
  zone_id uuid NOT NULL,
  is_bound boolean NOT NULL,
  CONSTRAINT control_change_zone_rule_change_id_zone_id_key UNIQUE (change_id, zone_id)
);
ALTER TABLE m8.control_change_zone_rule ENABLE ROW LEVEL SECURITY;
CREATE POLICY in_scope ON m8.control_change_zone_rule
  USING (zone_id = ANY ((SELECT string_to_array(current_setting('app.zones', true), ',')::uuid[])::uuid[]));

GRANT SELECT, INSERT, UPDATE, DELETE ON ALL TABLES IN SCHEMA m8 TO m8_module;

-- callers: one zone at the bottom, one in the middle with what is under it, one at the top with what is under it, all
CREATE TABLE m8.caller (name text PRIMARY KEY, zones text NOT NULL);
INSERT INTO m8.caller VALUES
  ('leaf',   (SELECT id::text FROM m8.zone WHERE n = 40)),
  ('branch', (SELECT string_agg(id::text, ',') FROM m8.zone WHERE n = 4 OR parent_id = (SELECT id FROM m8.zone WHERE n = 4))),
  ('top',    (SELECT string_agg(id::text, ',') FROM m8.zone WHERE n = 0 OR n BETWEEN 4 AND 12 OR n BETWEEN 40 AND 129)),
  ('all',    (SELECT string_agg(id::text, ',') FROM m8.zone)),
  ('nobody', '');
GRANT SELECT ON m8.caller, m8.zone, m8.control TO m8_module;
RESET ROLE;
VACUUM (ANALYZE) m8.zone_rule; VACUUM (ANALYZE) m8.zone;
