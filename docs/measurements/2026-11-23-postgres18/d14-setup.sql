-- D14 (FEAT-0017): a set of changes to controls, handed in and decided as one. Its members are ordinary changes
-- (FEAT-0011) that carry the set they belong to. A foreign key over (set, state) with ON UPDATE CASCADE makes the
-- state of a member follow the state of its set: no code can leave one behind. The two unique indexes of
-- FEAT-0011 (one waiting change per control, one per new code) stay the only guard against two changes waiting
-- for the same control, whether they come alone or in a set.
-- 5,000 controls, definitions of about 3 kB. Stand-ins: the content of a control is one jsonb column here.
\set ON_ERROR_STOP 1
DROP SCHEMA IF EXISTS m10 CASCADE;
DROP ROLE IF EXISTS m10_module; DROP ROLE IF EXISTS m10_owner;
CREATE ROLE m10_owner NOLOGIN; CREATE ROLE m10_module NOLOGIN;
CREATE SCHEMA m10 AUTHORIZATION m10_owner;
GRANT USAGE ON SCHEMA m10 TO m10_module;
SET ROLE m10_owner;

-- a definition of about 3 kB: texts, three parameters, two sets of checks with three rules each
CREATE FUNCTION m10.definition(p_n integer, p_rev integer, p_mode text DEFAULT 'enforce', p_checks boolean DEFAULT true)
RETURNS jsonb LANGUAGE sql IMMUTABLE AS $$
  SELECT jsonb_build_object(
    'name', 'Control ' || p_n || ' asks for one thing, revision ' || p_rev,
    'ruleType', (ARRAY['cfg', 'acl', 'fw'])[1 + p_n % 3],
    'severity', (ARRAY['critical', 'high', 'medium', 'low'])[1 + p_n % 4],
    'description', repeat('What the control asks for and why. ', 20),
    'remediation', repeat('How to put a finding right. ', 20),
    'assetTypes', '[]'::jsonb,
    'isBoundEverywhere', p_n % 5 <> 0,
    'parameters', jsonb_build_array(
      jsonb_build_object('name', 'maxIdleMinutes', 'label', 'Idle minutes', 'valueType', 'integer', 'strictness', 'max', 'defaultValue', jsonb_build_object('integerValue', 10 + p_rev)),
      jsonb_build_object('name', 'allowedServices', 'label', 'Services', 'valueType', 'string-list', 'strictness', 'subset', 'defaultValue', jsonb_build_object('stringListValue', jsonb_build_array('ssh', 'https'))),
      jsonb_build_object('name', 'mgmtNetworks', 'label', 'Management networks', 'valueType', 'cidr-list', 'strictness', 'within', 'defaultValue', jsonb_build_object('cidrListValue', jsonb_build_array('192.0.2.0/24')))),
    'checks', CASE WHEN p_checks THEN (
      SELECT jsonb_agg(jsonb_build_object('platforms', jsonb_build_array(p.code), 'rules', (
        SELECT jsonb_agg(jsonb_build_object(
          'label', 'Rule ' || r || ' of the check', 'within', jsonb_build_array('line vty <rest>'), 'having', '[]'::jsonb, 'lacking', '[]'::jsonb,
          'expect', 'present', 'line', 'exec-timeout <minutes:int> <rest>',
          'where', jsonb_build_array(jsonb_build_object('capture', 'minutes', 'operator', 'lte', 'parameter', 'maxIdleMinutes'))))
        FROM generate_series(1, 3) r)))
      FROM (VALUES ('generic-indented'), ('generic-braced')) p(code)) ELSE '[]'::jsonb END,
    'mode', p_mode)
$$;

CREATE TABLE m10.control (
  id uuid PRIMARY KEY DEFAULT uuidv7(),
  code text NOT NULL UNIQUE,
  status text NOT NULL DEFAULT 'active' CHECK (status IN ('active', 'retired')),
  active_version integer NOT NULL DEFAULT 1,
  definition jsonb NOT NULL,
  bound_zone_count integer NOT NULL DEFAULT 0,
  version integer NOT NULL DEFAULT 0
);
INSERT INTO m10.control (code, definition, bound_zone_count)
SELECT 'GR-CFG-' || lpad(g::text, 4, '0'), m10.definition(g, 0, CASE WHEN g % 7 = 0 THEN 'observe' ELSE 'enforce' END, g % 11 <> 0), CASE WHEN g % 10 = 0 THEN 3 ELSE 0 END
FROM generate_series(1, 5000) g;

CREATE TABLE m10.control_version (
  control_id uuid NOT NULL REFERENCES m10.control (id),
  number integer NOT NULL,
  definition jsonb NOT NULL,
  change_id uuid NOT NULL,
  proposed_by text NOT NULL,
  approved_by text NOT NULL,
  effective_at timestamptz NOT NULL DEFAULT now(),
  PRIMARY KEY (control_id, number)
);

CREATE TABLE m10.control_change_set (
  id uuid PRIMARY KEY DEFAULT uuidv7(),
  title text NOT NULL,
  state text NOT NULL DEFAULT 'draft' CHECK (state IN ('draft', 'proposed', 'approved', 'rejected')),
  entry_count integer NOT NULL DEFAULT 0,
  new_control_count integer NOT NULL DEFAULT 0,
  changed_control_count integer NOT NULL DEFAULT 0,
  unchanged_count integer NOT NULL DEFAULT 0,
  created_by text NOT NULL DEFAULT current_setting('app.actor', true) CHECK (created_by <> ''),
  submitted_at timestamptz,
  decided_by text,
  decided_at timestamptz,
  decision_comment text,
  version integer NOT NULL DEFAULT 0,
  CONSTRAINT control_change_set_decided_by_check CHECK (decided_by IS DISTINCT FROM created_by),
  CONSTRAINT control_change_set_id_state_key UNIQUE (id, state)
);

CREATE TABLE m10.control_change (
  id uuid PRIMARY KEY DEFAULT uuidv7(),
  control_id uuid REFERENCES m10.control (id),
  code text,
  base_version integer,
  state text NOT NULL DEFAULT 'draft' CHECK (state IN ('draft', 'proposed', 'approved', 'rejected')),
  definition jsonb,
  created_by text NOT NULL DEFAULT current_setting('app.actor', true) CHECK (created_by <> ''),
  decided_by text,
  decided_at timestamptz,
  decision_comment text,
  result_version integer,
  change_set_id uuid,
  set_position integer,
  changed_parts text[],
  CONSTRAINT control_change_decided_by_check CHECK (decided_by IS DISTINCT FROM created_by),
  CONSTRAINT control_change_target_check CHECK ((control_id IS NULL) <> (code IS NULL)),
  CONSTRAINT control_change_member_check CHECK ((change_set_id IS NULL) = (set_position IS NULL)),
  CONSTRAINT control_change_set_position_key UNIQUE (change_set_id, set_position),
  -- the state of a member is the state of its set: the set is moved, the members follow
  CONSTRAINT control_change_change_set_fkey FOREIGN KEY (change_set_id, state)
    REFERENCES m10.control_change_set (id, state) ON UPDATE CASCADE ON DELETE CASCADE
);
CREATE UNIQUE INDEX control_change_proposed_control_key ON m10.control_change (control_id) WHERE state = 'proposed';
CREATE UNIQUE INDEX control_change_proposed_code_key ON m10.control_change (code) WHERE state = 'proposed';

GRANT SELECT, INSERT, UPDATE, DELETE ON m10.control, m10.control_change_set, m10.control_change TO m10_module;
GRANT SELECT, INSERT ON m10.control_version TO m10_module;

-- which parts of a definition differ from the one in force
CREATE FUNCTION m10.changed_parts(p_old jsonb, p_new jsonb) RETURNS text[] LANGUAGE sql IMMUTABLE AS $$
  SELECT coalesce(array_agg(k ORDER BY k), '{}')
  FROM unnest(ARRAY['name', 'ruleType', 'severity', 'description', 'remediation', 'assetTypes', 'isBoundEverywhere', 'parameters', 'checks', 'mode']) k
  WHERE (p_old -> k) IS DISTINCT FROM (p_new -> k)
$$;

-- makes a draft set out of entries [{code, definition}]: an entry that says what is in force already is left out
CREATE FUNCTION m10.create_set(p_title text, p_entries jsonb) RETURNS uuid LANGUAGE plpgsql AS $$
DECLARE s uuid; n_new integer; n_changed integer; n_same integer;
BEGIN
  INSERT INTO m10.control_change_set (title) VALUES (p_title) RETURNING id INTO s;
  WITH e AS (
    SELECT (ord - 1)::integer AS pos, x ->> 'code' AS code, x -> 'definition' AS def
    FROM jsonb_array_elements(p_entries) WITH ORDINALITY AS t(x, ord)
  ), j AS (
    SELECT e.pos, e.code, e.def, c.id AS control_id, c.version, c.definition AS old FROM e LEFT JOIN m10.control c ON c.code = e.code
  ), ins AS (
    INSERT INTO m10.control_change (control_id, code, base_version, definition, change_set_id, set_position, changed_parts)
    SELECT j.control_id, CASE WHEN j.control_id IS NULL THEN j.code END, j.version, j.def, s, j.pos,
           CASE WHEN j.control_id IS NULL THEN '{}'::text[] ELSE m10.changed_parts(j.old, j.def) END
    FROM j WHERE j.control_id IS NULL OR j.old IS DISTINCT FROM j.def
    RETURNING control_id
  )
  SELECT count(*) FILTER (WHERE control_id IS NULL), count(*) FILTER (WHERE control_id IS NOT NULL) INTO n_new, n_changed FROM ins;
  n_same := jsonb_array_length(p_entries) - n_new - n_changed;
  UPDATE m10.control_change_set SET entry_count = n_new + n_changed, new_control_count = n_new, changed_control_count = n_changed, unchanged_count = n_same WHERE id = s;
  RETURN s;
END $$;

-- approves a set: the set is moved, its members follow; then each member takes effect, in the order of the codes
CREATE FUNCTION m10.approve_set(p_set uuid, p_actor text, p_comment text) RETURNS integer LANGUAGE plpgsql AS $$
DECLARE m record; cid uuid; ver integer; n integer := 0;
BEGIN
  UPDATE m10.control_change_set SET state = 'approved', decided_by = p_actor, decided_at = now(), decision_comment = p_comment, version = version + 1
  WHERE id = p_set AND state = 'proposed';
  IF NOT FOUND THEN RAISE EXCEPTION 'not waiting for approval'; END IF;
  FOR m IN
    SELECT ch.id, ch.control_id, ch.code, ch.definition, ch.created_by, coalesce(c.code, ch.code) AS k
    FROM m10.control_change ch LEFT JOIN m10.control c ON c.id = ch.control_id
    WHERE ch.change_set_id = p_set ORDER BY k
  LOOP
    IF m.control_id IS NULL THEN
      INSERT INTO m10.control (code, definition, version) VALUES (m.code, m.definition, 1) RETURNING id, active_version INTO cid, ver;
    ELSE
      UPDATE m10.control SET definition = m.definition, active_version = active_version + 1, version = version + 1
      WHERE id = m.control_id RETURNING id, active_version INTO cid, ver;
    END IF;
    INSERT INTO m10.control_version (control_id, number, definition, change_id, proposed_by, approved_by) VALUES (cid, ver, m.definition, m.id, m.created_by, p_actor);
    UPDATE m10.control_change SET control_id = cid, code = NULL, decided_by = p_actor, decided_at = now(), decision_comment = p_comment, result_version = ver WHERE id = m.id;
    n := n + 1;
  END LOOP;
  RETURN n;
END $$;

-- 200 entries for one set: 100 controls with a changed definition, 80 new ones, 20 that say what is in force.
-- p_from picks which controls, so that sets made with different values do not touch each other.
CREATE FUNCTION m10.entries(p_from integer) RETURNS jsonb LANGUAGE sql STABLE AS $$
  SELECT jsonb_agg(e ORDER BY ord) FROM (
    SELECT g AS ord, jsonb_build_object('code', 'GR-CFG-' || lpad((p_from + g)::text, 4, '0'), 'definition', m10.definition(p_from + g, 1)) AS e FROM generate_series(1, 100) g
    UNION ALL
    SELECT 100 + g, jsonb_build_object('code', 'GR-NEW-' || p_from || '-' || lpad(g::text, 3, '0'), 'definition', m10.definition(g, 0, 'observe')) FROM generate_series(1, 80) g
    UNION ALL
    SELECT 180 + g, jsonb_build_object('code', c.code, 'definition', c.definition) FROM generate_series(1, 20) g JOIN m10.control c ON c.code = 'GR-CFG-' || lpad((p_from + 100 + g)::text, 4, '0')
  ) t
$$;

-- the race of part 3: pairs of draft sets of 22 members that overlap in one control and one new code, the two in
-- opposite order, so that each side takes first what the other side takes last
CREATE TABLE m10.race_pair (r integer PRIMARY KEY, set_a uuid NOT NULL, set_b uuid NOT NULL);
CREATE TABLE m10.race_log (r integer NOT NULL, side integer NOT NULL, gated boolean NOT NULL, outcome text NOT NULL, waited_ms numeric NOT NULL);
CREATE SEQUENCE m10.round_a; CREATE SEQUENCE m10.round_b;
GRANT SELECT, INSERT, DELETE ON m10.race_pair, m10.race_log TO m10_module;
GRANT USAGE, SELECT, UPDATE ON SEQUENCE m10.round_a, m10.round_b TO m10_module;

CREATE FUNCTION m10.prepare_race(p_rounds integer) RETURNS void LANGUAGE plpgsql AS $$
DECLARE r integer; a uuid; b uuid; shared uuid; base integer;
BEGIN
  DELETE FROM m10.race_log; DELETE FROM m10.race_pair;
  DELETE FROM m10.control_change_set WHERE title LIKE 'race %';
  PERFORM setval('m10.round_a', 1, false); PERFORM setval('m10.round_b', 1, false);
  FOR r IN 1 .. p_rounds LOOP
    base := 600 + r * 41;   -- forty-one controls of its own for every round
    SELECT id INTO shared FROM m10.control WHERE code = 'GR-CFG-' || lpad(base::text, 4, '0');
    INSERT INTO m10.control_change_set (title, created_by) VALUES ('race ' || r || ' a', 'user-a') RETURNING id INTO a;
    INSERT INTO m10.control_change_set (title, created_by) VALUES ('race ' || r || ' b', 'user-b') RETURNING id INTO b;
    -- set a: the shared control first, the shared new code last; set b the other way round; twenty of its own between
    INSERT INTO m10.control_change (control_id, code, base_version, definition, change_set_id, set_position, created_by)
    SELECT CASE WHEN g = 0 THEN shared WHEN g BETWEEN 1 AND 20 THEN (SELECT id FROM m10.control WHERE code = 'GR-CFG-' || lpad((base + g)::text, 4, '0')) END,
           CASE WHEN g = 21 THEN 'GR-RACE-' || r END, 0, '{}'::jsonb, a, g, 'user-a'
    FROM generate_series(0, 21) g;
    INSERT INTO m10.control_change (control_id, code, base_version, definition, change_set_id, set_position, created_by)
    SELECT CASE WHEN g = 21 THEN shared WHEN g BETWEEN 1 AND 20 THEN (SELECT id FROM m10.control WHERE code = 'GR-CFG-' || lpad((base + 20 + g)::text, 4, '0')) END,
           CASE WHEN g = 0 THEN 'GR-RACE-' || r END, 0, '{}'::jsonb, b, g, 'user-b'
    FROM generate_series(0, 21) g;
    INSERT INTO m10.race_pair VALUES (r, a, b);
  END LOOP;
END $$;

-- one side of one round: waits until the other side has reached the round, then hands its set in
CREATE FUNCTION m10.race(p_side integer, p_r integer, p_gate boolean) RETURNS text LANGUAGE plpgsql AS $$
DECLARE s uuid; t0 timestamptz; outcome text; other bigint; tries integer := 0;
BEGIN
  SELECT CASE p_side WHEN 0 THEN set_a ELSE set_b END INTO s FROM m10.race_pair WHERE r = p_r;
  IF s IS NULL THEN RETURN 'no such round'; END IF;
  LOOP
    IF p_side = 0 THEN SELECT last_value INTO other FROM m10.round_b; ELSE SELECT last_value INTO other FROM m10.round_a; END IF;
    EXIT WHEN other >= p_r OR tries > 20000;
    PERFORM pg_sleep(0.0002); tries := tries + 1;
  END LOOP;
  t0 := clock_timestamp();
  BEGIN
    IF p_gate THEN PERFORM pg_advisory_xact_lock(4217017); END IF;
    UPDATE m10.control_change_set SET state = 'proposed', submitted_at = now(), version = version + 1 WHERE id = s AND state = 'draft';
    outcome := 'handed in';
  EXCEPTION
    WHEN unique_violation THEN outcome := 'refused';
    WHEN deadlock_detected THEN outcome := 'deadlock';
  END;
  INSERT INTO m10.race_log VALUES (p_r, p_side, p_gate, outcome, round(1000 * extract(epoch FROM clock_timestamp() - t0)::numeric, 2));
  RETURN outcome;
END $$;
RESET ROLE;
VACUUM (ANALYZE) m10.control;
