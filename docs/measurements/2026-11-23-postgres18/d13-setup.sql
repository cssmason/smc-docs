-- D13 (FEAT-0016): tasks from findings. The task module keeps one row for every finding that is still open
-- (its due date, the task it is in), groups findings into tasks by what they are about, the zone and the group the
-- assignment rules pick, lets a new finding join the task of its kind, and closes a task when none of its findings
-- is left open. Runs on top of d11-setup.sql and d12-setup.sql (schema m9): the 119,985 results that fail become
-- the findings.
-- "One task that takes new findings for a key" is a unique index, so two writers cannot open two.
\set ON_ERROR_STOP 1
SET client_min_messages = warning;
SET ROLE m9_owner;
DROP VIEW IF EXISTS m9.pub_finding, m9.pub_asset;
DROP TABLE IF EXISTS m9.arrival, m9.task_item, m9.task, m9.tracked_finding, m9.tracked_big, m9.finding, m9.asset,
  m9.due_policy, m9.assignment_rule, m9.assignee_group, m9.grouping_rule, m9.group_caller CASCADE;
DROP SEQUENCE IF EXISTS m9.task_number_seq, m9.arrival_seq, m9.resolve_seq;
DROP FUNCTION IF EXISTS m9.due_for, m9.group_for, m9.place_finding, m9.recount_task, m9.sync_finding, m9.open_batch,
  m9.preview_batch;

-- ---------------------------------------------------------------------------------------------------------------
-- what core has: assets and findings, each behind a view that carries the scope itself (DC-19)
-- ---------------------------------------------------------------------------------------------------------------
CREATE TABLE m9.asset AS
SELECT d.id, d.zone_id, 'sw-' || lpad(d.n::text, 5, '0') AS name,
  (ARRAY['switch', 'router', 'firewall'])[1 + (d.n / 360) % 3] AS asset_type, 'unit-' || ((d.n / 360) % 7) AS owner_unit
FROM m9.device d;
ALTER TABLE m9.asset ADD PRIMARY KEY (id);
CREATE VIEW m9.pub_asset AS
SELECT a.* FROM m9.asset a
WHERE a.zone_id = ANY ((SELECT string_to_array(current_setting('app.zones', true), ',')::uuid[])::uuid[]);

-- the part of a finding every kind has. opened_at: since when it is open this time (the first time, or the time it
-- came back). source_observed_at: when the data the last judgement rests on was taken, as the source says.
CREATE TABLE m9.finding (
  id uuid PRIMARY KEY DEFAULT uuidv7(),
  kind text NOT NULL,
  dedup_key text NOT NULL,
  title text NOT NULL,
  zone_id uuid NOT NULL,
  asset_id uuid,
  subject_kind text NOT NULL,
  subject_id uuid NOT NULL,
  state text NOT NULL DEFAULT 'open' CHECK (state IN ('open', 'resolved')),
  reported_severity text,
  severity text,
  first_seen_at timestamptz NOT NULL,
  opened_at timestamptz NOT NULL,
  last_seen_at timestamptz NOT NULL,
  source_observed_at timestamptz,
  resolved_at timestamptz,
  version integer NOT NULL DEFAULT 0,
  CONSTRAINT finding_kind_dedup_key_key UNIQUE (kind, dedup_key)
);
-- one finding in ten was resolved once and came back: first seen long ago, open again since the result changed
INSERT INTO m9.finding (kind, dedup_key, title, zone_id, asset_id, subject_kind, subject_id, reported_severity,
  first_seen_at, opened_at, last_seen_at, source_observed_at)
SELECT 'compliance', r.control_id || ':' || r.asset_id, 'Control ' || r.control_code, r.zone_id, r.asset_id, 'control', r.control_id,
  (ARRAY['critical', 'high', 'medium', 'low'])[r.severity_rank],
  r.outcome_changed_at - CASE WHEN hashtext(r.id::text) % 10 = 0 THEN interval '90 days' ELSE interval '0' END,
  r.outcome_changed_at, now() - interval '3 hours', now() - interval '5 hours'
FROM m9.evaluation_result r WHERE r.outcome = 'fail' AND NOT r.is_observed;
CREATE INDEX finding_open_idx ON m9.finding (id) WHERE state = 'open';
CREATE VIEW m9.pub_finding AS
SELECT f.* FROM m9.finding f
WHERE f.zone_id = ANY ((SELECT string_to_array(current_setting('app.zones', true), ',')::uuid[])::uuid[]);

-- ---------------------------------------------------------------------------------------------------------------
-- what the task module has
-- ---------------------------------------------------------------------------------------------------------------
-- 61 groups; the first is the built-in one nobody is a member of
CREATE TABLE m9.assignee_group (id uuid PRIMARY KEY DEFAULT uuidv7(), n int NOT NULL UNIQUE, name text NOT NULL,
  group_ref text UNIQUE, is_enabled boolean NOT NULL DEFAULT true);
INSERT INTO m9.assignee_group (n, name, group_ref)
SELECT g, CASE WHEN g = 0 THEN 'unassigned' ELSE 'group-' || g END, CASE WHEN g > 0 THEN 'idp-group-' || g END FROM generate_series(0, 60) g;

-- 60 rules and the default one. For each of the 30 zones of the third level: its firewalls go to one group,
-- everything else under it to another. The first to hold wins.
CREATE TABLE m9.assignment_rule (
  id uuid PRIMARY KEY DEFAULT uuidv7(),
  position integer NOT NULL UNIQUE,
  name text NOT NULL,
  zone_ids uuid[],
  asset_types text[],
  owner_units text[],
  assignee_group_id uuid NOT NULL REFERENCES m9.assignee_group (id),
  is_default boolean NOT NULL DEFAULT false,
  is_enabled boolean NOT NULL DEFAULT true
);
INSERT INTO m9.assignment_rule (position, name, zone_ids, asset_types, assignee_group_id)
SELECT 2 * z.n, 'firewalls under ' || z.name, ARRAY[z.id], ARRAY['firewall'], (SELECT id FROM m9.assignee_group WHERE n = 2 * (z.n - 9) - 1)
FROM m9.zone z WHERE z.n BETWEEN 10 AND 39
UNION ALL
SELECT 2 * z.n + 1, 'everything under ' || z.name, ARRAY[z.id], NULL, (SELECT id FROM m9.assignee_group WHERE n = 2 * (z.n - 9))
FROM m9.zone z WHERE z.n BETWEEN 10 AND 39;
INSERT INTO m9.assignment_rule (position, name, assignee_group_id, is_default)
VALUES (1000000, 'default', (SELECT id FROM m9.assignee_group WHERE n = 0), true);

-- days by priority; a zone may have its own line and the fewest days of the chain count
CREATE TABLE m9.due_policy (
  id uuid PRIMARY KEY DEFAULT uuidv7(),
  priority_rank smallint NOT NULL CHECK (priority_rank BETWEEN 1 AND 4),
  zone_id uuid REFERENCES m9.zone (id),
  days integer NOT NULL CHECK (days >= 1),
  grace_days integer NOT NULL DEFAULT 0,
  CONSTRAINT due_policy_priority_rank_zone_id_key UNIQUE NULLS NOT DISTINCT (priority_rank, zone_id)
);
INSERT INTO m9.due_policy (priority_rank, zone_id, days) VALUES (1, NULL, 7), (2, NULL, 30), (3, NULL, 90), (4, NULL, 180),
  (1, (SELECT id FROM m9.zone WHERE n = 1), 3), (2, (SELECT id FROM m9.zone WHERE n = 1), 15),
  (1, (SELECT id FROM m9.zone WHERE n = 12), 2);

-- one line for a kind of finding: from which severity a task is opened without a person, how many a task takes
CREATE TABLE m9.grouping_rule (finding_kind text PRIMARY KEY, is_auto_open_enabled boolean NOT NULL DEFAULT false,
  auto_open_from_rank smallint NOT NULL DEFAULT 2, max_open_findings integer NOT NULL DEFAULT 200);
INSERT INTO m9.grouping_rule (finding_kind) VALUES ('compliance'), ('connectivity'), ('vulnerability');

-- one row for a finding that is open, with what the task module adds to it
CREATE TABLE m9.tracked_finding (
  finding_id uuid PRIMARY KEY,
  finding_kind text NOT NULL,
  zone_id uuid NOT NULL,
  asset_id uuid,
  subject_kind text NOT NULL,
  subject_id uuid NOT NULL,
  title text NOT NULL,
  severity_rank smallint NOT NULL CHECK (severity_rank BETWEEN 1 AND 4),
  severity_source text NOT NULL CHECK (severity_source IN ('scored', 'reported', 'none')),
  first_seen_at timestamptz NOT NULL,
  counted_from_at timestamptz NOT NULL,
  due_at timestamptz NOT NULL,
  due_days integer NOT NULL,
  grace_days integer NOT NULL,
  due_policy_id uuid NOT NULL,
  task_id uuid,
  finding_version integer NOT NULL,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),
  version integer NOT NULL DEFAULT 0
);
-- the list of findings without a task, the soonest due first or the most severe first: for a caller with many zones
-- in order through the whole table, for a caller with a few zones the top of each zone merged (as in D11)
CREATE INDEX tracked_finding_pool_due_idx ON m9.tracked_finding (due_at, finding_id) WHERE task_id IS NULL;
CREATE INDEX tracked_finding_zone_pool_due_idx ON m9.tracked_finding (zone_id, due_at, finding_id) WHERE task_id IS NULL;
CREATE INDEX tracked_finding_pool_severity_idx ON m9.tracked_finding (severity_rank, due_at, finding_id) WHERE task_id IS NULL;
CREATE INDEX tracked_finding_zone_pool_severity_idx ON m9.tracked_finding (zone_id, severity_rank, due_at, finding_id) WHERE task_id IS NULL;
-- every finding, with or without a task; and the findings about one control
CREATE INDEX tracked_finding_due_idx ON m9.tracked_finding (due_at, finding_id);
CREATE INDEX tracked_finding_zone_due_idx ON m9.tracked_finding (zone_id, due_at, finding_id);
CREATE INDEX tracked_finding_subject_idx ON m9.tracked_finding (subject_id, zone_id, due_at, finding_id);
CREATE INDEX tracked_finding_task_id_idx ON m9.tracked_finding (task_id) WHERE task_id IS NOT NULL;
ALTER TABLE m9.tracked_finding ENABLE ROW LEVEL SECURITY;
CREATE POLICY in_scope ON m9.tracked_finding
  USING (zone_id = ANY ((SELECT string_to_array(current_setting('app.zones', true), ',')::uuid[])::uuid[]));

CREATE SEQUENCE m9.task_number_seq;
CREATE TABLE m9.task (
  id uuid PRIMARY KEY DEFAULT uuidv7(),
  number text NOT NULL UNIQUE,
  kind text NOT NULL CHECK (kind IN ('manual', 'finding')),
  title text NOT NULL,
  state text NOT NULL DEFAULT 'open' CHECK (state IN ('open', 'in-progress', 'pending-confirmation', 'closed', 'cancelled')),
  priority_rank smallint NOT NULL,
  zone_id uuid NOT NULL,
  assignee_group_id uuid NOT NULL REFERENCES m9.assignee_group (id),
  assigned_by_rule uuid,
  -- what the task groups: the kind of finding, what it is about, and the group the rules picked when it was opened
  finding_kind text,
  subject_kind text,
  subject_id uuid,
  grouped_group_id uuid,
  accepts_findings boolean NOT NULL DEFAULT false,
  due_at timestamptz NOT NULL,
  finding_count integer NOT NULL DEFAULT 0,
  open_finding_count integer NOT NULL DEFAULT 0,
  reported_done_at timestamptz,
  closed_at timestamptz,
  close_reason text,
  created_by text NOT NULL,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),
  version integer NOT NULL DEFAULT 0
);
-- at most one unfinished task takes new findings for a key
CREATE UNIQUE INDEX task_accepting_key ON m9.task (finding_kind, subject_id, zone_id, grouped_group_id)
  WHERE accepts_findings AND state IN ('open', 'in-progress', 'pending-confirmation');
CREATE INDEX task_pending_idx ON m9.task (reported_done_at) WHERE kind = 'finding' AND state = 'pending-confirmation';
CREATE INDEX task_by_zone ON m9.task (zone_id, due_at, id) WHERE state IN ('open', 'in-progress', 'pending-confirmation');
CREATE INDEX task_by_group ON m9.task (assignee_group_id, due_at, id) WHERE state IN ('open', 'in-progress', 'pending-confirmation');
ALTER TABLE m9.task ENABLE ROW LEVEL SECURITY;
-- the two ways to see a task (D7): its zone is in scope, or it is with a group of the caller
CREATE POLICY in_scope ON m9.task USING (
  zone_id = ANY ((SELECT string_to_array(current_setting('app.zones', true), ',')::uuid[])::uuid[])
  OR assignee_group_id = ANY ((SELECT coalesce(array_agg(g.id), '{}') FROM m9.assignee_group g
       WHERE g.group_ref IN (SELECT jsonb_array_elements_text(nullif(current_setting('app.groups', true), '')::jsonb)))::uuid[]));

-- what a task holds: for a task from findings one row for a finding, with what it said when it joined
CREATE TABLE m9.task_item (
  id uuid PRIMARY KEY DEFAULT uuidv7(),
  task_id uuid NOT NULL REFERENCES m9.task (id),
  finding_id uuid,
  asset_id uuid,
  asset_name text,
  asset_type text,
  severity_rank smallint,
  first_seen_at timestamptz,
  counted_from_at timestamptz,
  due_at timestamptz,
  due_days integer,
  grace_days integer,
  due_policy_id uuid,
  last_seen_at timestamptz,
  source_observed_at timestamptz,
  resolved_at timestamptz,
  released_at timestamptz,
  release_reason text,
  reopened_count integer NOT NULL DEFAULT 0,
  created_at timestamptz NOT NULL DEFAULT now()
);
-- a finding is in one unfinished place at a time
CREATE UNIQUE INDEX task_item_open_finding_key ON m9.task_item (finding_id)
  WHERE finding_id IS NOT NULL AND resolved_at IS NULL AND released_at IS NULL;
CREATE UNIQUE INDEX task_item_task_id_finding_id_key ON m9.task_item (task_id, finding_id) WHERE finding_id IS NOT NULL AND released_at IS NULL;
CREATE INDEX task_item_task_id_idx ON m9.task_item (task_id, due_at, id);
ALTER TABLE m9.task_item ENABLE ROW LEVEL SECURITY;
CREATE POLICY of_a_task_in_sight ON m9.task_item USING (EXISTS (SELECT 1 FROM m9.task t WHERE t.id = task_id));

GRANT SELECT, INSERT, UPDATE, DELETE ON m9.tracked_finding, m9.task, m9.task_item TO m9_module;
GRANT SELECT ON m9.pub_finding, m9.pub_asset, m9.assignee_group, m9.assignment_rule, m9.due_policy, m9.grouping_rule, m9.zone TO m9_module;
GRANT USAGE ON SEQUENCE m9.task_number_seq TO m9_module;

-- ---------------------------------------------------------------------------------------------------------------
-- the rules, as the module runs them (functions here so that pgbench can call them; in the product they are Java
-- with one statement each, so these times are a floor). All are plpgsql: a session plans each statement once.
-- ---------------------------------------------------------------------------------------------------------------
-- the days of a priority in a zone: the fewest of the lines of the zone, every zone above it and the line for all
CREATE FUNCTION m9.due_for(p_rank smallint, p_zone uuid, p_from timestamptz,
  OUT due_at timestamptz, OUT days integer, OUT grace_days integer, OUT policy_id uuid)
LANGUAGE plpgsql STABLE AS $$
BEGIN
  WITH RECURSIVE chain AS (
    SELECT id, parent_id FROM m9.zone WHERE id = p_zone
    UNION ALL SELECT z.id, z.parent_id FROM chain c JOIN m9.zone z ON z.id = c.parent_id)
  SELECT p_from + p.days * interval '24 hours', p.days, p.grace_days, p.id INTO due_at, days, grace_days, policy_id
  FROM m9.due_policy p
  WHERE p.priority_rank = p_rank AND (p.zone_id IS NULL OR p.zone_id IN (SELECT id FROM chain))
  ORDER BY p.days, (p.zone_id IS NULL), p.id LIMIT 1;
END $$;

-- the group of one finding: the first rule in order whose parts all hold for its zone and its asset
CREATE FUNCTION m9.group_for(p_zone uuid, p_asset uuid, OUT group_id uuid, OUT rule_id uuid, OUT is_default boolean)
LANGUAGE plpgsql STABLE AS $$
BEGIN
  WITH RECURSIVE chain AS (
    SELECT id, parent_id FROM m9.zone WHERE id = p_zone
    UNION ALL SELECT z.id, z.parent_id FROM chain c JOIN m9.zone z ON z.id = c.parent_id),
  a AS (SELECT asset_type, owner_unit FROM m9.pub_asset WHERE id = p_asset)
  SELECT r.assignee_group_id, r.id, r.is_default INTO group_id, rule_id, is_default
  FROM m9.assignment_rule r JOIN m9.assignee_group g ON g.id = r.assignee_group_id
  WHERE r.is_enabled AND (r.is_default OR g.is_enabled)
    AND (r.zone_ids IS NULL OR r.zone_ids && ARRAY(SELECT id FROM chain))
    AND (r.asset_types IS NULL OR (SELECT asset_type FROM a) = ANY (r.asset_types))
    AND (r.owner_units IS NULL OR (SELECT owner_unit FROM a) = ANY (r.owner_units))
  ORDER BY r.position LIMIT 1;
END $$;

-- a task follows its findings: how many are left, the most severe of them, the one due first; none left closes it
CREATE FUNCTION m9.recount_task(p_task uuid) RETURNS text
LANGUAGE plpgsql AS $$
DECLARE s record; st text;
BEGIN
  PERFORM 1 FROM m9.task WHERE id = p_task FOR UPDATE;
  SELECT count(*) AS total, count(*) FILTER (WHERE resolved_at IS NULL) AS open,
    min(severity_rank) FILTER (WHERE resolved_at IS NULL) AS rank, min(due_at) FILTER (WHERE resolved_at IS NULL) AS due
  INTO s FROM m9.task_item WHERE task_id = p_task AND released_at IS NULL;
  UPDATE m9.task SET finding_count = s.total, open_finding_count = s.open,
    priority_rank = coalesce(s.rank, priority_rank), due_at = coalesce(s.due, due_at),
    state = CASE WHEN s.open = 0 THEN 'closed' ELSE state END,
    closed_at = CASE WHEN s.open = 0 THEN now() END,
    close_reason = CASE WHEN s.open = 0 THEN 'no-open-findings' END,
    accepts_findings = accepts_findings AND s.open > 0,
    version = version + 1, updated_at = now()
  WHERE id = p_task AND state IN ('open', 'in-progress', 'pending-confirmation')
  RETURNING state INTO st;
  RETURN st;
END $$;

-- put a finding that has no task where it belongs: into the unfinished task of its key, or into a new one when the
-- caller may open one, or nowhere. The group is the one the rules pick for this finding.
CREATE FUNCTION m9.place_finding(p_finding uuid, p_group uuid, p_rule uuid, p_actor text, p_may_open boolean) RETURNS text
LANGUAGE plpgsql AS $$
DECLARE t m9.tracked_finding; tk m9.task; lim integer; a record; outcome text := 'joined'; came_back boolean;
BEGIN
  SELECT * INTO t FROM m9.tracked_finding WHERE finding_id = p_finding;
  SELECT max_open_findings INTO lim FROM m9.grouping_rule WHERE finding_kind = t.finding_kind;
  lim := coalesce(lim, 200);
  LOOP
    SELECT * INTO tk FROM m9.task
    WHERE finding_kind = t.finding_kind AND subject_id = t.subject_id AND zone_id = t.zone_id AND grouped_group_id = p_group
      AND accepts_findings AND state IN ('open', 'in-progress', 'pending-confirmation')
    FOR UPDATE;
    EXIT WHEN FOUND;
    IF NOT p_may_open THEN RETURN 'pool'; END IF;
    INSERT INTO m9.task (number, kind, title, priority_rank, zone_id, assignee_group_id, assigned_by_rule,
      finding_kind, subject_kind, subject_id, grouped_group_id, accepts_findings, due_at, created_by)
    VALUES ('TK-2026-' || to_char(nextval('m9.task_number_seq'), 'FM99999990000'), 'finding', t.title, t.severity_rank, t.zone_id, p_group, p_rule,
      t.finding_kind, t.subject_kind, t.subject_id, p_group, true, t.due_at, p_actor)
    ON CONFLICT (finding_kind, subject_id, zone_id, grouped_group_id)
      WHERE accepts_findings AND state IN ('open', 'in-progress', 'pending-confirmation') DO NOTHING
    RETURNING * INTO tk;
    IF FOUND THEN outcome := 'opened'; EXIT; END IF;
    -- somebody else opened it in the meantime: go round and join theirs
  END LOOP;
  SELECT name, asset_type INTO a FROM m9.pub_asset WHERE id = t.asset_id;
  -- a finding that was resolved in this task and came back takes its row again
  UPDATE m9.task_item SET resolved_at = NULL, reopened_count = reopened_count + 1, severity_rank = t.severity_rank,
    counted_from_at = t.counted_from_at, due_at = t.due_at, due_days = t.due_days, grace_days = t.grace_days, due_policy_id = t.due_policy_id
  WHERE task_id = tk.id AND finding_id = p_finding AND released_at IS NULL;
  came_back := FOUND;
  IF NOT came_back THEN
    INSERT INTO m9.task_item (task_id, finding_id, asset_id, asset_name, asset_type, severity_rank, first_seen_at,
      counted_from_at, due_at, due_days, grace_days, due_policy_id)
    VALUES (tk.id, p_finding, t.asset_id, a.name, a.asset_type, t.severity_rank, t.first_seen_at,
      t.counted_from_at, t.due_at, t.due_days, t.grace_days, t.due_policy_id);
  END IF;
  UPDATE m9.tracked_finding SET task_id = tk.id, updated_at = now(), version = version + 1 WHERE finding_id = p_finding;
  UPDATE m9.task SET finding_count = finding_count + CASE WHEN came_back THEN 0 ELSE 1 END, open_finding_count = open_finding_count + 1,
    priority_rank = least(priority_rank, t.severity_rank), due_at = least(due_at, t.due_at),
    accepts_findings = open_finding_count + 1 < lim,
    state = CASE WHEN state = 'pending-confirmation' THEN 'in-progress' ELSE state END,
    version = version + 1, updated_at = now()
  WHERE id = tk.id;
  RETURN outcome;
END $$;

-- bring one finding in line with what core says now. Called for every event about a finding and by the job that
-- compares the two sides; the same call twice changes nothing the second time, and the order of events does not matter.
CREATE FUNCTION m9.sync_finding(p_finding uuid, p_actor text DEFAULT 'workflow.finding-tasks') RETURNS text
LANGUAGE plpgsql AS $$
DECLARE f m9.finding; t m9.tracked_finding; d record; g record; rank smallint; src text; auto_rank smallint; auto_on boolean; tid uuid;
BEGIN
  SELECT * INTO f FROM m9.pub_finding WHERE id = p_finding;
  SELECT * INTO t FROM m9.tracked_finding WHERE finding_id = p_finding FOR UPDATE;
  IF f.id IS NULL OR f.state <> 'open' THEN
    IF t.finding_id IS NULL THEN RETURN 'nothing'; END IF;
    UPDATE m9.task_item SET resolved_at = now()
    WHERE finding_id = p_finding AND resolved_at IS NULL AND released_at IS NULL RETURNING task_id INTO tid;
    DELETE FROM m9.tracked_finding WHERE finding_id = p_finding;
    IF tid IS NOT NULL THEN RETURN 'resolved, task ' || m9.recount_task(tid); END IF;
    RETURN 'resolved';
  END IF;
  src := CASE WHEN f.severity IS NOT NULL THEN 'scored' WHEN f.reported_severity IS NOT NULL THEN 'reported' ELSE 'none' END;
  rank := CASE coalesce(f.severity, f.reported_severity) WHEN 'critical' THEN 1 WHEN 'high' THEN 2 WHEN 'medium' THEN 3 ELSE 4 END;
  IF t.finding_id IS NULL THEN
    SELECT * INTO d FROM m9.due_for(rank, f.zone_id, f.opened_at);
    INSERT INTO m9.tracked_finding (finding_id, finding_kind, zone_id, asset_id, subject_kind, subject_id, title, severity_rank,
      severity_source, first_seen_at, counted_from_at, due_at, due_days, grace_days, due_policy_id, finding_version)
    VALUES (f.id, f.kind, f.zone_id, f.asset_id, f.subject_kind, f.subject_id, f.title, rank, src, f.first_seen_at, f.opened_at,
      d.due_at, d.days, d.grace_days, d.policy_id, f.version);
  ELSIF t.zone_id <> f.zone_id OR t.severity_rank <> rank THEN
    SELECT * INTO d FROM m9.due_for(rank, f.zone_id, t.counted_from_at);
    IF t.zone_id <> f.zone_id AND t.task_id IS NOT NULL THEN
      -- a task has one zone: the finding leaves it and is placed again in its new zone
      UPDATE m9.task_item SET released_at = now(), release_reason = 'zone-changed'
      WHERE finding_id = p_finding AND resolved_at IS NULL AND released_at IS NULL;
      PERFORM m9.recount_task(t.task_id);
      t.task_id := NULL;
    END IF;
    UPDATE m9.tracked_finding SET zone_id = f.zone_id, severity_rank = rank, severity_source = src, due_at = d.due_at,
      due_days = d.days, grace_days = d.grace_days, due_policy_id = d.policy_id, task_id = t.task_id,
      finding_version = f.version, updated_at = now(), version = version + 1
    WHERE finding_id = p_finding;
    IF t.task_id IS NOT NULL THEN
      UPDATE m9.task_item SET severity_rank = rank, due_at = d.due_at, due_days = d.days, grace_days = d.grace_days, due_policy_id = d.policy_id
      WHERE finding_id = p_finding AND resolved_at IS NULL AND released_at IS NULL;
      RETURN 'changed, task ' || m9.recount_task(t.task_id);
    END IF;
  ELSE
    -- nothing the task module goes by has changed; a finding that waits without a task keeps waiting
    RETURN 'nothing';
  END IF;
  -- it has just arrived, or its zone or severity changed and it has no task: the task of its key if there is one,
  -- a new one when the kind opens tasks from this severity
  SELECT is_auto_open_enabled, auto_open_from_rank INTO auto_on, auto_rank FROM m9.grouping_rule WHERE finding_kind = f.kind;
  SELECT * INTO g FROM m9.group_for(f.zone_id, f.asset_id);
  RETURN m9.place_finding(p_finding, g.group_id, g.rule_id, p_actor, src <> 'none' AND coalesce(auto_on, false) AND rank <= auto_rank);
END $$;

-- what a batch a person picked would become, by key: how many findings, the task they would join
CREATE FUNCTION m9.preview_batch(p_findings uuid[])
RETURNS TABLE (zone_id uuid, subject_id uuid, group_id uuid, finding_count bigint, priority_rank smallint, due_at timestamptz, joins_task uuid)
LANGUAGE sql STABLE AS $$
  SELECT t.zone_id, t.subject_id, g.group_id, count(*), min(t.severity_rank), min(t.due_at),
    (SELECT k.id FROM m9.task k WHERE k.finding_kind = t.finding_kind AND k.subject_id = t.subject_id AND k.zone_id = t.zone_id
       AND k.grouped_group_id = g.group_id AND k.accepts_findings AND k.state IN ('open', 'in-progress', 'pending-confirmation'))
  FROM m9.tracked_finding t CROSS JOIN LATERAL m9.group_for(t.zone_id, t.asset_id) g
  WHERE t.finding_id = ANY (p_findings) AND t.task_id IS NULL
  GROUP BY t.finding_kind, t.subject_id, t.zone_id, g.group_id
$$;

-- a person opens tasks from the findings they picked. Keys are taken in one order, so two batches cannot wait on each other.
CREATE FUNCTION m9.open_batch(p_findings uuid[], p_actor text) RETURNS TABLE (opened bigint, joined bigint)
LANGUAGE plpgsql AS $$
DECLARE r record; o text; n_open bigint := 0; n_join bigint := 0;
BEGIN
  FOR r IN
    SELECT t.finding_id, g.group_id, g.rule_id
    FROM m9.tracked_finding t CROSS JOIN LATERAL m9.group_for(t.zone_id, t.asset_id) g
    WHERE t.finding_id = ANY (p_findings) AND t.task_id IS NULL
    ORDER BY t.finding_kind, t.subject_id, t.zone_id, g.group_id, t.finding_id
    FOR UPDATE OF t
  LOOP
    o := m9.place_finding(r.finding_id, r.group_id, r.rule_id, p_actor, true);
    IF o = 'opened' THEN n_open := n_open + 1; ELSE n_join := n_join + 1; END IF;
  END LOOP;
  RETURN QUERY SELECT n_open, n_join;
END $$;
GRANT EXECUTE ON ALL FUNCTIONS IN SCHEMA m9 TO m9_module;

-- callers by group, for the second way to see a task
CREATE TABLE m9.group_caller (name text PRIMARY KEY, groups text NOT NULL);
INSERT INTO m9.group_caller VALUES ('member', '["idp-group-2"]'), ('stranger', '["idp-group-none"]');
GRANT SELECT ON m9.group_caller TO m9_module;
RESET ROLE;
ANALYZE m9.asset; ANALYZE m9.finding; ANALYZE m9.assignment_rule; ANALYZE m9.due_policy; ANALYZE m9.assignee_group;
