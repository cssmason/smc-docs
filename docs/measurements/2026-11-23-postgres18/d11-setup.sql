-- D11 (FEAT-0013): evaluation results. One row for a device and a control in force for it, kept current.
-- The table is zone governed and keeps the usual policy; the row carries what the lists filter and sort by
-- (code, severity and type of the control at the version evaluated), so that a list reads one table.
-- Two ways to read a sorted page are compared: in order through the whole table, and the top of each zone merged.
-- A result is rewritten only when something about it changes; when the device was last evaluated is on its snapshot.
-- 400 zones (360 with devices), 20,000 devices, 60 controls with checks: 1,200,000 results,
-- 10 in 100 fail, 5 in 100 could not be evaluated.
\set ON_ERROR_STOP 1
DROP SCHEMA IF EXISTS m9 CASCADE;
DROP ROLE IF EXISTS m9_module; DROP ROLE IF EXISTS m9_owner;
CREATE ROLE m9_owner NOLOGIN; CREATE ROLE m9_module NOLOGIN;
CREATE SCHEMA m9 AUTHORIZATION m9_owner;
GRANT USAGE ON SCHEMA m9 TO m9_module;
SET ROLE m9_owner;

CREATE TABLE m9.zone (id uuid PRIMARY KEY DEFAULT uuidv7(), n int NOT NULL UNIQUE);
INSERT INTO m9.zone (n) SELECT g FROM generate_series(0, 399) g;
CREATE TABLE m9.control (id uuid PRIMARY KEY DEFAULT uuidv7(), n int NOT NULL UNIQUE, code text NOT NULL UNIQUE,
  severity_rank smallint NOT NULL, rule_type text NOT NULL);
INSERT INTO m9.control (n, code, severity_rank, rule_type)
SELECT g, 'GR-CFG-' || lpad(g::text, 3, '0'), 1 + g % 4, CASE WHEN g % 5 = 0 THEN 'acl' ELSE 'cfg' END FROM generate_series(1, 60) g;
CREATE TABLE m9.device (id uuid PRIMARY KEY DEFAULT uuidv7(), n int NOT NULL UNIQUE, zone_id uuid NOT NULL);
INSERT INTO m9.device (n, zone_id) SELECT g, (SELECT id FROM m9.zone WHERE n = 40 + g % 360) FROM generate_series(1, 20000) g;

-- the snapshot a device is evaluated from; pending_since is the queue of the evaluation job
CREATE TABLE m9.config_snapshot (
  id uuid PRIMARY KEY DEFAULT uuidv7(),
  asset_id uuid NOT NULL UNIQUE,
  zone_id uuid NOT NULL,
  pending_since timestamptz,
  evaluated_at timestamptz
);
INSERT INTO m9.config_snapshot (asset_id, zone_id, pending_since)
SELECT id, zone_id, CASE WHEN n % 20 = 0 THEN now() - make_interval(secs => n) END FROM m9.device;
CREATE INDEX config_snapshot_pending_idx ON m9.config_snapshot (pending_since) WHERE pending_since IS NOT NULL;

CREATE TABLE m9.evaluation_result (
  id uuid PRIMARY KEY DEFAULT uuidv7(),
  asset_id uuid NOT NULL,
  control_id uuid NOT NULL,
  zone_id uuid NOT NULL,
  control_code text NOT NULL,
  control_version integer NOT NULL,
  severity_rank smallint NOT NULL,
  rule_type text NOT NULL,
  outcome text NOT NULL CHECK (outcome IN ('pass', 'fail', 'error')),
  error_reason text,
  is_observed boolean NOT NULL DEFAULT false,
  parameters jsonb NOT NULL DEFAULT '[]',
  evidence jsonb NOT NULL DEFAULT '[]',
  evidence_count integer NOT NULL DEFAULT 0,
  snapshot_id uuid,
  outcome_changed_at timestamptz NOT NULL DEFAULT now(),
  finding_id uuid,
  CONSTRAINT evaluation_result_asset_id_control_id_key UNIQUE (asset_id, control_id)
);
INSERT INTO m9.evaluation_result (asset_id, control_id, zone_id, control_code, control_version, severity_rank, rule_type,
  outcome, error_reason, parameters, evidence, evidence_count, outcome_changed_at)
SELECT d.id, c.id, d.zone_id, c.code, 1 + c.n % 3, c.severity_rank, c.rule_type,
  o.outcome, CASE WHEN o.outcome = 'error' THEN 'parameter-missing' END,
  jsonb_build_array(jsonb_build_object('name', 'maxIdleMinutes', 'value', jsonb_build_object('integerValue', 10), 'setBy', 'zone', 'setByZoneId', d.zone_id)),
  CASE WHEN o.outcome = 'fail' THEN jsonb_build_array(jsonb_build_object('ruleIndex', 0, 'kind', 'wrong-value',
    'expected', 'exec-timeout <m:int> <rest>  [m lte 10; m gte 1]', 'block', jsonb_build_object('lineNumber', 33, 'text', 'line vty 5 15'),
    'lines', jsonb_build_array(jsonb_build_object('lineNumber', 34, 'text', 'exec-timeout 30 0')), 'lineCount', 1)) ELSE '[]' END,
  CASE WHEN o.outcome = 'fail' THEN 1 ELSE 0 END,
  now() - make_interval(days => (d.n + c.n) % 60, secs => (d.n * 7 + c.n) % 86400)
FROM m9.device d CROSS JOIN m9.control c
CROSS JOIN LATERAL (SELECT CASE WHEN (d.n * 31 + c.n * 17) % 100 < 10 THEN 'fail' WHEN (d.n * 31 + c.n * 17) % 100 < 15 THEN 'error' ELSE 'pass' END AS outcome) o;

-- The lists sort by severity, then code. A caller with many zones walks an index of the whole table in order and
-- lets the policy drop the rest (the first three). A caller with a few zones takes the top of each zone and merges
-- (the next two). The planner cannot tell the two callers apart: the policy hands it the zones as one value.
-- For the same reason it takes the zone index for a bitmap when the caller has every zone; the lists that walk in
-- order turn bitmap scans off for their transaction (d11-run.sh).
CREATE INDEX evaluation_result_severity_idx ON m9.evaluation_result (severity_rank, control_code, id);
CREATE INDEX evaluation_result_fail_idx ON m9.evaluation_result (severity_rank, control_code, id) WHERE outcome = 'fail';
CREATE INDEX evaluation_result_error_idx ON m9.evaluation_result (severity_rank, control_code, id) WHERE outcome = 'error';
CREATE INDEX evaluation_result_zone_severity_idx ON m9.evaluation_result (zone_id, severity_rank, control_code, id);
CREATE INDEX evaluation_result_zone_not_pass_idx ON m9.evaluation_result (zone_id, outcome, severity_rank, control_code, id) WHERE outcome <> 'pass';
CREATE INDEX evaluation_result_control_idx ON m9.evaluation_result (control_id, outcome, id);
CREATE INDEX evaluation_result_outcome_changed_at_idx ON m9.evaluation_result (outcome_changed_at DESC, id);

ALTER TABLE m9.evaluation_result ENABLE ROW LEVEL SECURITY;
CREATE POLICY in_scope ON m9.evaluation_result
  USING (zone_id = ANY ((SELECT string_to_array(current_setting('app.zones', true), ',')::uuid[])::uuid[]));
ALTER TABLE m9.config_snapshot ENABLE ROW LEVEL SECURITY;
CREATE POLICY in_scope ON m9.config_snapshot
  USING (zone_id = ANY ((SELECT string_to_array(current_setting('app.zones', true), ',')::uuid[])::uuid[]));
GRANT SELECT, INSERT, UPDATE, DELETE ON ALL TABLES IN SCHEMA m9 TO m9_module;

-- callers: one zone, twenty zones, a hundred zones, every zone, none
CREATE TABLE m9.caller (name text PRIMARY KEY, zones text NOT NULL);
INSERT INTO m9.caller VALUES
  ('one',    (SELECT id::text FROM m9.zone WHERE n = 40)),
  ('twenty', (SELECT string_agg(id::text, ',') FROM m9.zone WHERE n BETWEEN 40 AND 59)),
  ('hundred', (SELECT string_agg(id::text, ',') FROM m9.zone WHERE n BETWEEN 40 AND 139)),
  ('all',    (SELECT string_agg(id::text, ',') FROM m9.zone)),
  ('nobody', '');
GRANT SELECT ON m9.caller TO m9_module;
RESET ROLE;
VACUUM (ANALYZE) m9.evaluation_result; VACUUM (ANALYZE) m9.config_snapshot; ANALYZE m9.zone; ANALYZE m9.device; ANALYZE m9.control;
