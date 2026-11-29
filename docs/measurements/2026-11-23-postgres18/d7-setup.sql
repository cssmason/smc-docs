-- D7 (FEAT-0009): a task is visible to the people whose zone scope holds its zone, and to the members of the group it
-- is assigned to. 600,000 tasks in 400 zones and 200 groups, 15 % of them unfinished. Two tables with the same rows:
--   task_zone: the usual policy, zone only
--   task_both: zone, or the group is one of the caller's groups (app.groups, a JSON array of group references)
\set ON_ERROR_STOP 1
DROP SCHEMA IF EXISTS m7 CASCADE;
DROP ROLE IF EXISTS m7_module; DROP ROLE IF EXISTS m7_owner;
CREATE ROLE m7_owner NOLOGIN; CREATE ROLE m7_module NOLOGIN;
CREATE SCHEMA m7 AUTHORIZATION m7_owner;
GRANT USAGE ON SCHEMA m7 TO m7_module;
SET ROLE m7_owner;

CREATE TABLE m7.zone (id uuid PRIMARY KEY DEFAULT uuidv7(), n int NOT NULL UNIQUE);
INSERT INTO m7.zone (n) SELECT g FROM generate_series(0, 399) g;
CREATE TABLE m7.assignee_group (id uuid PRIMARY KEY DEFAULT uuidv7(), n int NOT NULL UNIQUE, group_ref text NOT NULL UNIQUE);
INSERT INTO m7.assignee_group (n, group_ref) SELECT g, 'group-' || lpad(g::text, 3, '0') FROM generate_series(0, 199) g;

CREATE TABLE m7.task_zone (
  id uuid PRIMARY KEY DEFAULT uuidv7(),
  zone_id uuid NOT NULL,
  assignee_group_id uuid NOT NULL,
  state text NOT NULL,
  priority text NOT NULL,
  due_at timestamptz NOT NULL,
  title text NOT NULL
);
INSERT INTO m7.task_zone (zone_id, assignee_group_id, state, priority, due_at, title)
SELECT z.id, a.id,
       CASE WHEN r.s < 0.85 THEN 'closed' WHEN r.s < 0.95 THEN 'open' WHEN r.s < 0.99 THEN 'in-progress' ELSE 'pending-confirmation' END,
       (ARRAY['critical','high','medium','low'])[1 + g % 4],
       now() + (r.d * 180 - 90) * interval '1 day',
       'task ' || g
FROM generate_series(1, 600000) g
JOIN LATERAL (SELECT floor(400 * power(random(), 2) + g * 0)::int AS zi, floor(200 * power(random(), 2) + g * 0)::int AS gi, random() + g * 0 AS s, random() + g * 0 AS d) r ON true
JOIN m7.zone z ON z.n = r.zi
JOIN m7.assignee_group a ON a.n = r.gi;
CREATE TABLE m7.task_both (LIKE m7.task_zone INCLUDING ALL);
INSERT INTO m7.task_both SELECT * FROM m7.task_zone;

CREATE INDEX task_zone_by_zone ON m7.task_zone (zone_id, due_at, id) WHERE state IN ('open', 'in-progress', 'pending-confirmation');
CREATE INDEX task_zone_by_group ON m7.task_zone (assignee_group_id, due_at, id) WHERE state IN ('open', 'in-progress', 'pending-confirmation');
CREATE INDEX task_zone_by_due ON m7.task_zone (due_at, id) INCLUDE (zone_id, assignee_group_id) WHERE state IN ('open', 'in-progress', 'pending-confirmation');
CREATE INDEX task_both_by_zone ON m7.task_both (zone_id, due_at, id) WHERE state IN ('open', 'in-progress', 'pending-confirmation');
CREATE INDEX task_both_by_group ON m7.task_both (assignee_group_id, due_at, id) WHERE state IN ('open', 'in-progress', 'pending-confirmation');
CREATE INDEX task_both_by_due ON m7.task_both (due_at, id) INCLUDE (zone_id, assignee_group_id) WHERE state IN ('open', 'in-progress', 'pending-confirmation');

ALTER TABLE m7.task_zone ENABLE ROW LEVEL SECURITY;
ALTER TABLE m7.task_both ENABLE ROW LEVEL SECURITY;
CREATE POLICY in_scope ON m7.task_zone
  USING (zone_id = ANY ((SELECT string_to_array(current_setting('app.zones', true), ',')::uuid[])::uuid[]));
CREATE POLICY in_scope ON m7.task_both
  USING (zone_id = ANY ((SELECT string_to_array(current_setting('app.zones', true), ',')::uuid[])::uuid[])
      OR assignee_group_id = ANY ((SELECT coalesce(array_agg(g.id), '{}') FROM m7.assignee_group g
           WHERE g.group_ref IN (SELECT jsonb_array_elements_text(nullif(current_setting('app.groups', true), '')::jsonb)))::uuid[]));
GRANT SELECT, INSERT, UPDATE, DELETE ON ALL TABLES IN SCHEMA m7 TO m7_module;

-- callers: zones around the middle of the size ranking, groups likewise
CREATE TABLE m7.caller (name text PRIMARY KEY, zones text NOT NULL, groups text NOT NULL, visible bigint);
WITH zs AS (SELECT zone_id, row_number() OVER (ORDER BY count(*) DESC, zone_id) AS rn FROM m7.task_zone GROUP BY 1),
     gs AS (SELECT assignee_group_id AS gid, row_number() OVER (ORDER BY count(*) DESC, assignee_group_id) AS rn FROM m7.task_zone GROUP BY 1),
     z20 AS (SELECT string_agg(zone_id::text, ',') AS zones FROM zs WHERE rn BETWEEN 41 AND 60),
     g2 AS (SELECT coalesce(jsonb_agg(a.group_ref), '[]')::text AS groups FROM gs JOIN m7.assignee_group a ON a.id = gs.gid WHERE rn BETWEEN 21 AND 22)
INSERT INTO m7.caller (name, zones, groups)
SELECT 'analyst', z20.zones, '[]' FROM z20
UNION ALL SELECT 'handler', '', g2.groups FROM g2
UNION ALL SELECT 'both', z20.zones, g2.groups FROM z20, g2;
GRANT SELECT ON m7.caller TO m7_module;
RESET ROLE;
VACUUM (ANALYZE) m7.task_zone; VACUUM (ANALYZE) m7.task_both;
