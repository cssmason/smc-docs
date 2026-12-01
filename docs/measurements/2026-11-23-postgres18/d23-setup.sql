-- D23 (FEAT-0034): the daily look that ends open findings no scan has confirmed for 90 days: which findings it
-- leaves alone because a source that still reports them is itself stale, and how it ends the others in batches.
-- Runs on the findings of D21 with the counts D21 keeps (run d21-run.sh first).
-- Made up: five sources of scan results, the first of them stale; every open finding is reported by one source and
-- one in five by a second one. The run makes one open finding in twenty 100 days old ("last seen" stands for the
-- time a scan last confirmed the finding, as in D22) and puts everything back at the end.
\set ON_ERROR_STOP 1
SET ROLE m16_owner;
DO $$ BEGIN
  IF to_regclass('m16.old_was') IS NOT NULL THEN   -- a run that stopped half way: put the findings back first
    ALTER TABLE m16.finding_detail ENABLE TRIGGER sync_upd;
    UPDATE m16.finding_detail d SET state = 'open', resolution = NULL, resolved_at = NULL, last_seen_at = w.last_seen_at
    FROM m16.old_was w WHERE d.id = w.id;
  END IF;
END $$;
ALTER TABLE m16.finding_detail DISABLE TRIGGER sync_ins;
ALTER TABLE m16.finding_detail DISABLE TRIGGER sync_upd;
DROP TABLE IF EXISTS m16.old_was, m16.scan_source, m16.finding_link, m16.lapse_candidate, m16.batch_time;

CREATE TABLE m16.scan_source (id uuid PRIMARY KEY, n int NOT NULL UNIQUE, is_stale boolean NOT NULL);
INSERT INTO m16.scan_source SELECT uuidv7(), g, g = 0 FROM generate_series(0, 4) g;

-- which sources still report a finding
CREATE TABLE m16.finding_link (
  finding_id   uuid NOT NULL,
  source_id    uuid NOT NULL,
  is_reporting boolean NOT NULL DEFAULT true,
  PRIMARY KEY (finding_id, source_id)
);
INSERT INTO m16.finding_link (finding_id, source_id)
  SELECT d.id, s.id FROM m16.finding_detail d JOIN m16.scan_source s ON s.n = abs(hashtext(d.id::text)) % 5
  WHERE d.state = 'open';
INSERT INTO m16.finding_link (finding_id, source_id)
  SELECT d.id, s.id
  FROM m16.finding_detail d
  JOIN m16.scan_source s ON s.n = (abs(hashtext(d.id::text)) % 5 + 1 + abs(hashtext('s' || d.id::text)) % 4) % 5
  WHERE d.state = 'open' AND abs(hashtext('t' || d.id::text)) % 5 = 0;

-- the findings the run makes old, with the time to put back
CREATE TABLE m16.old_was AS
  SELECT id, last_seen_at FROM m16.finding_detail WHERE state = 'open' AND abs(hashtext('o' || id::text)) % 20 = 0;
ALTER TABLE m16.old_was ADD PRIMARY KEY (id);

-- the findings one look found, to be ended a batch at a time
CREATE TABLE m16.lapse_candidate (run_id int NOT NULL, finding_id uuid NOT NULL, PRIMARY KEY (run_id, finding_id));
-- how long each batch took
CREATE TABLE m16.batch_time (way text NOT NULL, n int NOT NULL, ms numeric NOT NULL, ended int NOT NULL);

GRANT SELECT ON m16.scan_source, m16.finding_link TO m16_module;
ANALYZE m16.scan_source; ANALYZE m16.finding_link; ANALYZE m16.old_was;
