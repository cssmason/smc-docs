-- D17 (FEAT-0029): the score and the severity of findings. Runs on the data of D16 (3,000,000 findings of 20,000
-- weaknesses); run d16-setup.sql first.
-- Adds the shared part of every finding as core keeps it (one row for each finding of D16, without a severity yet),
-- the score of each weakness as the scoring module keeps it, and the outbox with one row of delivery for each of two
-- subscribers, as FEAT-0005 lays it out.
-- The severity a scanner reported and the score worked out here are unrelated in this data (in real data they agree
-- more often than not), so the first scoring changes the level of more findings than it would in production.
-- The table of findings is filled to :ff percent of each page (pass -v ff=85 to leave room for updates in place).
\set ON_ERROR_STOP 1
\if :{?ff}
\else
\set ff 100
\endif
SET ROLE m16_owner;
DROP TABLE IF EXISTS m16.core_finding, m16.weakness_score, m16.outbox, m16.outbox_delivery, m16.new_batch CASCADE;

CREATE TABLE m16.core_finding (
  id uuid PRIMARY KEY,
  kind text NOT NULL, dedup_key text NOT NULL, title text NOT NULL,
  zone_id uuid NOT NULL, asset_id uuid,
  subject_kind text NOT NULL, subject_id uuid NOT NULL, data_source_id uuid NOT NULL,
  state text NOT NULL CHECK (state IN ('open', 'resolved')),
  reported_severity text, severity text,
  disposition text NOT NULL DEFAULT 'none', disposition_ref uuid, rate_effect text,
  first_seen_at timestamptz NOT NULL, opened_at timestamptz NOT NULL, last_seen_at timestamptz NOT NULL,
  source_observed_at timestamptz, resolved_at timestamptz, paused_at timestamptz, resumed_at timestamptz,
  created_at timestamptz NOT NULL DEFAULT now(), updated_at timestamptz NOT NULL DEFAULT now(), version int NOT NULL DEFAULT 1,
  CONSTRAINT core_finding_kind_dedup_key UNIQUE (kind, dedup_key)
) WITH (fillfactor = :ff);
INSERT INTO m16.core_finding (id, kind, dedup_key, title, zone_id, asset_id, subject_kind, subject_id, data_source_id, state,
                              reported_severity, first_seen_at, opened_at, last_seen_at, source_observed_at, resolved_at)
SELECT f.id, 'vulnerability', f.finding_key::text, w.title || ': out-of-bounds read while checking a certificate name',
       f.zone_id, f.asset_id, 'weakness', f.weakness_id, '00000000-0000-7000-8000-000000000001', f.state,
       (ARRAY['critical', 'high', 'medium', 'low'])[f.reported_severity_rank],
       f.first_seen_at, f.opened_at, f.last_seen_at, f.last_seen_at, f.resolved_at
FROM m16.finding_detail f JOIN m16.weakness w ON w.id = f.weakness_id;
CREATE INDEX core_finding_asset ON m16.core_finding (asset_id);
CREATE INDEX core_finding_subject ON m16.core_finding (subject_kind, subject_id);
CREATE INDEX core_finding_zone ON m16.core_finding (zone_id, state, id);
ALTER TABLE m16.core_finding ENABLE ROW LEVEL SECURITY;
CREATE POLICY in_scope ON m16.core_finding
  USING (zone_id = ANY ((SELECT string_to_array(current_setting('app.zones', true), ',')::uuid[])::uuid[]));

-- a fifth of the weaknesses have a public exploit as far as a scanner says
UPDATE m16.weakness SET exploit_available = true WHERE n % 5 = 1;

CREATE TABLE m16.weakness_score (
  weakness_id uuid PRIMARY KEY,
  score smallint NOT NULL,
  severity_rank smallint NOT NULL,
  factors jsonb NOT NULL,
  formula_number int NOT NULL,
  intel_updated_at timestamptz,
  computed_at timestamptz NOT NULL DEFAULT now(),
  created_at timestamptz NOT NULL DEFAULT now(), updated_at timestamptz NOT NULL DEFAULT now(), version int NOT NULL DEFAULT 0
);

CREATE TABLE m16.outbox (
  id uuid PRIMARY KEY DEFAULT uuidv7(),
  name text NOT NULL, entity_kind text NOT NULL, entity_id uuid NOT NULL, entity_version int NOT NULL,
  payload jsonb NOT NULL, occurred_at timestamptz NOT NULL DEFAULT now()
);
CREATE TABLE m16.outbox_delivery (
  event_id uuid NOT NULL, subscriber text NOT NULL, status text NOT NULL DEFAULT 'pending', attempts int NOT NULL DEFAULT 0,
  next_attempt_at timestamptz NOT NULL DEFAULT now(), last_error text,
  PRIMARY KEY (subscriber, event_id)
);
CREATE INDEX outbox_delivery_due ON m16.outbox_delivery (subscriber, next_attempt_at) WHERE status = 'pending';

-- 100 batches of 1,000 open findings anywhere, as a subscriber would get them from "finding opened" events
CREATE TABLE m16.new_batch (b int PRIMARY KEY, ids uuid[] NOT NULL);
INSERT INTO m16.new_batch
SELECT b, array_agg(id) FROM (SELECT id, (row_number() OVER (ORDER BY finding_key) - 1) / 1000 AS b FROM m16.finding_detail WHERE state = 'open') s
WHERE b < 100 GROUP BY b;

GRANT SELECT, INSERT, UPDATE, DELETE ON ALL TABLES IN SCHEMA m16 TO m16_module;
RESET ROLE;
VACUUM (ANALYZE) m16.core_finding; VACUUM (ANALYZE) m16.weakness; ANALYZE m16.new_batch;
SELECT count(*) AS findings, pg_size_pretty(pg_table_size('m16.core_finding')) AS table_size, pg_size_pretty(pg_indexes_size('m16.core_finding')) AS indexes FROM m16.core_finding;
