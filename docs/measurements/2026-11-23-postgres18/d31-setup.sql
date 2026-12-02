-- D31 (FEAT-0042): the counts of the findings the task module tracks, kept by triggers. A stand-in for
-- workflow.tracked_finding as FEAT-0016 and FEAT-0024 draft it: one row for a finding that is open (2,540,748 rows,
-- the open findings of D16 to D19 with the tasks of D20 and the dispositions of D19), the nine indexes of FEAT-0016
-- (the four of "no task yet" with the condition FEAT-0024 adds), the standard row policy. Beside it the table of kept
-- numbers and two ways to keep them: written by the statement that changes a finding (with or without the one lock
-- FEAT-0033 uses), or noted by that statement and written once when the transaction commits. The zones, scopes and
-- the role are those of D16; nothing of theirs is changed here.
\set ON_ERROR_STOP 1
SET client_min_messages = warning;
DROP SCHEMA IF EXISTS m31 CASCADE;
CREATE SCHEMA m31;
GRANT USAGE ON SCHEMA m31 TO m16_module;

CREATE TABLE m31.tracked_finding AS
SELECT c.id AS finding_id,
       -- every finding of D16 is a vulnerability; one in ten is called a compliance finding and one in fifty a
       -- violation here, so that the kind is a dimension with something in it
       CASE WHEN (hashtext(c.id::text) & 2147483647) % 50 = 0 THEN 'connectivity'
            WHEN (hashtext(c.id::text) & 2147483647) % 10 = 1 THEN 'compliance' ELSE 'vulnerability' END AS finding_kind,
       c.zone_id, c.asset_id, c.subject_kind, c.subject_id, left(c.title, 60) AS title,
       (CASE c.severity WHEN 'critical' THEN 1 WHEN 'high' THEN 2 WHEN 'medium' THEN 3 ELSE 4 END)::smallint AS severity_rank,
       'scored'::text AS severity_source, c.first_seen_at, coalesce(t.counted_from_at, c.opened_at) AS counted_from_at,
       coalesce(t.due_at, c.opened_at + interval '30 days') AS due_at, 30 AS due_days, 7 AS grace_days,
       t.task_id, c.disposition, c.disposition_ref, c.version AS finding_version,
       now() AS created_at, now() AS updated_at, 0 AS version,
       row_number() OVER (ORDER BY c.id)::int AS n
FROM m16.core_finding c JOIN m16.tracked_finding t ON t.finding_id = c.id
WHERE c.state = 'open';
ALTER TABLE m31.tracked_finding
  ADD PRIMARY KEY (finding_id),
  ALTER COLUMN finding_kind SET NOT NULL, ALTER COLUMN zone_id SET NOT NULL, ALTER COLUMN severity_rank SET NOT NULL,
  ALTER COLUMN due_at SET NOT NULL, ALTER COLUMN disposition SET NOT NULL,
  ADD CHECK (severity_rank BETWEEN 1 AND 4), ADD CHECK (disposition IN ('none', 'excepted', 'muted'));
CREATE UNIQUE INDEX tracked_finding_n ON m31.tracked_finding (n);   -- only to pick rows in this measurement
-- the nine indexes of FEAT-0016 (d13-setup.sql); "no task yet" also means under no exception and not muted (FEAT-0024)
CREATE INDEX tracked_finding_pool_due_idx ON m31.tracked_finding (due_at, finding_id) WHERE task_id IS NULL AND disposition = 'none';
CREATE INDEX tracked_finding_zone_pool_due_idx ON m31.tracked_finding (zone_id, due_at, finding_id) WHERE task_id IS NULL AND disposition = 'none';
CREATE INDEX tracked_finding_pool_severity_idx ON m31.tracked_finding (severity_rank, due_at, finding_id) WHERE task_id IS NULL AND disposition = 'none';
CREATE INDEX tracked_finding_zone_pool_severity_idx ON m31.tracked_finding (zone_id, severity_rank, due_at, finding_id) WHERE task_id IS NULL AND disposition = 'none';
CREATE INDEX tracked_finding_due_idx ON m31.tracked_finding (due_at, finding_id);
CREATE INDEX tracked_finding_zone_due_idx ON m31.tracked_finding (zone_id, due_at, finding_id);
CREATE INDEX tracked_finding_subject_idx ON m31.tracked_finding (subject_id, zone_id, due_at, finding_id);
CREATE INDEX tracked_finding_task_id_idx ON m31.tracked_finding (task_id) WHERE task_id IS NOT NULL;
ALTER TABLE m31.tracked_finding ENABLE ROW LEVEL SECURITY;
CREATE POLICY in_scope ON m31.tracked_finding
  USING (zone_id = ANY ((SELECT string_to_array(current_setting('app.zones', true), ',')::uuid[])::uuid[]));
GRANT SELECT, INSERT, UPDATE, DELETE ON m31.tracked_finding TO m16_module;

-- The kept numbers: how many tracked findings a zone has of one kind, one severity, with or without a task, under
-- one disposition. Only the trigger writes them; the module may read.
CREATE TABLE m31.zone_tracked_count (
  zone_id uuid NOT NULL,
  finding_kind text NOT NULL,
  severity_rank smallint NOT NULL,
  has_task boolean NOT NULL,
  disposition text NOT NULL,
  open_count integer NOT NULL,
  PRIMARY KEY (zone_id, finding_kind, severity_rank, has_task, disposition));
INSERT INTO m31.zone_tracked_count
SELECT zone_id, finding_kind, severity_rank, task_id IS NOT NULL, disposition, count(*) FROM m31.tracked_finding GROUP BY 1, 2, 3, 4, 5;
ALTER TABLE m31.zone_tracked_count ENABLE ROW LEVEL SECURITY;
CREATE POLICY in_scope ON m31.zone_tracked_count
  USING (zone_id = ANY ((SELECT string_to_array(current_setting('app.zones', true), ',')::uuid[])::uuid[]));
GRANT SELECT ON m31.zone_tracked_count TO m16_module;

-- The first way: the statement writes the kept numbers itself. One function for three triggers, each fired once for a
-- statement with the rows it touched. It first looks whether the statement changed anything that is counted (a due
-- date worked out again changes nothing), then, with m31.queue on, takes the one lock of the kept numbers, and writes
-- the differences in the order of the key.
-- "Changed anything" is asked of the differences added up by key, which is linear in the rows touched. The first
-- form of this function compared the old and the new row of each finding with a join of the two transition tables,
-- as D21 did for statements of 500 rows; for one statement of 20,000 rows that changed nothing counted that join took
-- about half a minute (the planner knows nothing about a transition table and loops). m31.pairwise = on brings that
-- form back, and part 2 of the run shows it once.
CREATE FUNCTION m31.tracked_count_sync() RETURNS trigger LANGUAGE plpgsql SECURITY DEFINER SET search_path = pg_catalog, pg_temp AS $$
BEGIN
  IF TG_OP = 'UPDATE' AND current_setting('m31.pairwise', true) = 'on' THEN
    IF NOT EXISTS (SELECT 1 FROM old_rows o JOIN new_rows n ON n.finding_id = o.finding_id
        WHERE (o.zone_id, o.finding_kind, o.severity_rank, o.task_id IS NOT NULL, o.disposition)
              IS DISTINCT FROM (n.zone_id, n.finding_kind, n.severity_rank, n.task_id IS NOT NULL, n.disposition)) THEN
      RETURN NULL;
    END IF;
  ELSIF TG_OP = 'UPDATE' THEN
    IF NOT EXISTS (SELECT 1 FROM (
        SELECT zone_id, finding_kind, severity_rank, task_id IS NOT NULL AS has_task, disposition, 1 AS d FROM new_rows
        UNION ALL SELECT zone_id, finding_kind, severity_rank, task_id IS NOT NULL, disposition, -1 FROM old_rows) x
        GROUP BY zone_id, finding_kind, severity_rank, has_task, disposition HAVING sum(d) <> 0) THEN
      RETURN NULL;
    END IF;
  END IF;
  IF current_setting('m31.queue', true) = 'on' THEN PERFORM pg_advisory_xact_lock(2026120231); END IF;
  IF TG_OP = 'INSERT' THEN
    INSERT INTO m31.zone_tracked_count AS t
    SELECT zone_id, finding_kind, severity_rank, task_id IS NOT NULL, disposition, count(*) FROM new_rows GROUP BY 1, 2, 3, 4, 5 ORDER BY 1, 2, 3, 4, 5
    ON CONFLICT (zone_id, finding_kind, severity_rank, has_task, disposition) DO UPDATE SET open_count = t.open_count + EXCLUDED.open_count;
  ELSIF TG_OP = 'DELETE' THEN
    INSERT INTO m31.zone_tracked_count AS t
    SELECT zone_id, finding_kind, severity_rank, task_id IS NOT NULL, disposition, -count(*) FROM old_rows GROUP BY 1, 2, 3, 4, 5 ORDER BY 1, 2, 3, 4, 5
    ON CONFLICT (zone_id, finding_kind, severity_rank, has_task, disposition) DO UPDATE SET open_count = t.open_count + EXCLUDED.open_count;
  ELSE
    INSERT INTO m31.zone_tracked_count AS t
    SELECT zone_id, finding_kind, severity_rank, has_task, disposition, sum(d) FROM (
      SELECT zone_id, finding_kind, severity_rank, task_id IS NOT NULL AS has_task, disposition, 1 AS d FROM new_rows
      UNION ALL SELECT zone_id, finding_kind, severity_rank, task_id IS NOT NULL, disposition, -1 FROM old_rows) x
    GROUP BY 1, 2, 3, 4, 5 HAVING sum(d) <> 0 ORDER BY 1, 2, 3, 4, 5
    ON CONFLICT (zone_id, finding_kind, severity_rank, has_task, disposition) DO UPDATE SET open_count = t.open_count + EXCLUDED.open_count;
  END IF;
  RETURN NULL;
END $$;
CREATE TRIGGER tracked_count_ins AFTER INSERT ON m31.tracked_finding REFERENCING NEW TABLE AS new_rows
  FOR EACH STATEMENT EXECUTE FUNCTION m31.tracked_count_sync();
CREATE TRIGGER tracked_count_upd AFTER UPDATE ON m31.tracked_finding REFERENCING OLD TABLE AS old_rows NEW TABLE AS new_rows
  FOR EACH STATEMENT EXECUTE FUNCTION m31.tracked_count_sync();
CREATE TRIGGER tracked_count_del AFTER DELETE ON m31.tracked_finding REFERENCING OLD TABLE AS old_rows
  FOR EACH STATEMENT EXECUTE FUNCTION m31.tracked_count_sync();

-- The second way: the statement only notes its differences, and the transaction writes the kept numbers once, when it
-- commits. A row of the notes is a difference one transaction has not written yet; nobody but that transaction sees
-- it, and it is gone when the transaction ends either way. The first note a transaction makes carries is_first, and
-- only that row queues the constraint trigger, so the writing happens once however many statements there were. It
-- takes the rows of the kept numbers in the order of the key, as the last thing the transaction does, and holds them
-- only until the commit is done: two transactions cannot wait for each other over these rows.
-- Both functions reach the notes through the index on the transaction, and are told to: the table is empty whenever
-- nobody is in the middle of a transaction, so the planner would read it from end to end, past the notes other
-- transactions left behind until a vacuum takes them away. The first run of this measurement did that; with five
-- changes a transaction it was a quarter slower than writing directly.
CREATE TABLE m31.tracked_count_pending (
  xact xid8 NOT NULL,
  is_first boolean NOT NULL,
  zone_id uuid NOT NULL,
  finding_kind text NOT NULL,
  severity_rank smallint NOT NULL,
  has_task boolean NOT NULL,
  disposition text NOT NULL,
  delta integer NOT NULL);
CREATE INDEX tracked_count_pending_xact_idx ON m31.tracked_count_pending (xact);
CREATE FUNCTION m31.tracked_count_note() RETURNS trigger LANGUAGE plpgsql SECURITY DEFINER SET search_path = pg_catalog, pg_temp
  SET enable_seqscan = off SET enable_bitmapscan = off AS $$
BEGIN
  IF TG_OP = 'INSERT' THEN
    INSERT INTO m31.tracked_count_pending
    SELECT pg_current_xact_id(),
           row_number() OVER () = 1 AND NOT EXISTS (SELECT 1 FROM m31.tracked_count_pending p WHERE p.xact = pg_current_xact_id()),
           zone_id, finding_kind, severity_rank, task_id IS NOT NULL, disposition, count(*) FROM new_rows GROUP BY 3, 4, 5, 6, 7;
  ELSIF TG_OP = 'DELETE' THEN
    INSERT INTO m31.tracked_count_pending
    SELECT pg_current_xact_id(),
           row_number() OVER () = 1 AND NOT EXISTS (SELECT 1 FROM m31.tracked_count_pending p WHERE p.xact = pg_current_xact_id()),
           zone_id, finding_kind, severity_rank, task_id IS NOT NULL, disposition, -count(*) FROM old_rows GROUP BY 3, 4, 5, 6, 7;
  ELSE
    -- a statement that changed nothing counted adds up to zero for every key and notes nothing
    INSERT INTO m31.tracked_count_pending
    SELECT pg_current_xact_id(),
           row_number() OVER () = 1 AND NOT EXISTS (SELECT 1 FROM m31.tracked_count_pending p WHERE p.xact = pg_current_xact_id()),
           zone_id, finding_kind, severity_rank, has_task, disposition, sum(d) FROM (
      SELECT zone_id, finding_kind, severity_rank, task_id IS NOT NULL AS has_task, disposition, 1 AS d FROM new_rows
      UNION ALL SELECT zone_id, finding_kind, severity_rank, task_id IS NOT NULL, disposition, -1 FROM old_rows) x
    GROUP BY 3, 4, 5, 6, 7 HAVING sum(d) <> 0;
  END IF;
  RETURN NULL;
END $$;
CREATE FUNCTION m31.tracked_count_apply() RETURNS trigger LANGUAGE plpgsql SECURITY DEFINER SET search_path = pg_catalog, pg_temp
  SET enable_seqscan = off SET enable_bitmapscan = off AS $$
BEGIN
  WITH mine AS (DELETE FROM m31.tracked_count_pending WHERE xact = pg_current_xact_id()
                RETURNING zone_id, finding_kind, severity_rank, has_task, disposition, delta)
  INSERT INTO m31.zone_tracked_count AS t
  SELECT zone_id, finding_kind, severity_rank, has_task, disposition, sum(delta) FROM mine
  GROUP BY 1, 2, 3, 4, 5 HAVING sum(delta) <> 0 ORDER BY 1, 2, 3, 4, 5
  ON CONFLICT (zone_id, finding_kind, severity_rank, has_task, disposition) DO UPDATE SET open_count = t.open_count + EXCLUDED.open_count;
  RETURN NULL;
END $$;
CREATE CONSTRAINT TRIGGER tracked_count_apply AFTER INSERT ON m31.tracked_count_pending
  DEFERRABLE INITIALLY DEFERRED FOR EACH ROW WHEN (NEW.is_first) EXECUTE FUNCTION m31.tracked_count_apply();
CREATE TRIGGER tracked_note_ins AFTER INSERT ON m31.tracked_finding REFERENCING NEW TABLE AS new_rows
  FOR EACH STATEMENT EXECUTE FUNCTION m31.tracked_count_note();
CREATE TRIGGER tracked_note_upd AFTER UPDATE ON m31.tracked_finding REFERENCING OLD TABLE AS old_rows NEW TABLE AS new_rows
  FOR EACH STATEMENT EXECUTE FUNCTION m31.tracked_count_note();
CREATE TRIGGER tracked_note_del AFTER DELETE ON m31.tracked_finding REFERENCING OLD TABLE AS old_rows
  FOR EACH STATEMENT EXECUTE FUNCTION m31.tracked_count_note();

-- every trigger on the findings starts switched off: each part of the run says which way is on
ALTER TABLE m31.tracked_finding DISABLE TRIGGER USER;

VACUUM (ANALYZE) m31.tracked_finding;
VACUUM (ANALYZE) m31.zone_tracked_count;
