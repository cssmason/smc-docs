-- D20 (FEAT-0032): changing the formula of the scores. Runs on the data of D16 to D19 (20,000 weaknesses with their
-- scores, 2,540,000 open findings, 300,000 assets with theirs); run d19-run.sh first. d20-run.sh brings the findings
-- in line with the scores and then runs this file.
-- Adds what the trial of a change has to ask the task module: a row for every open finding with its due date (the days
-- of its severity, 7, 30, 90 or 180, counted from a day in the last sixty, so that findings of every age up to twice
-- the term of a high one are there), and a task for each zone and weakness that has findings of high or critical
-- severity under no exception and no mute rule.
\set ON_ERROR_STOP 1
SET ROLE m16_owner;
TRUNCATE m16.outbox, m16.outbox_delivery;
DROP TABLE IF EXISTS m16.tracked_finding, m16.task, m16.due_policy, m16.trial_weakness, m16.formula_backup;

CREATE TABLE m16.due_policy (severity text PRIMARY KEY, severity_rank smallint NOT NULL UNIQUE, days int NOT NULL);
INSERT INTO m16.due_policy VALUES ('critical', 1, 7), ('high', 2, 30), ('medium', 3, 90), ('low', 4, 180);

CREATE TABLE m16.tracked_finding AS
  SELECT c.id AS finding_id, c.zone_id, c.subject_id, c.severity, f.at AS counted_from_at,
         f.at + make_interval(days => p.days) AS due_at, NULL::uuid AS task_id, c.disposition <> 'none' AS is_covered
  FROM m16.core_finding c JOIN m16.due_policy p ON p.severity = c.severity
  CROSS JOIN LATERAL (SELECT date_trunc('day', now()) - make_interval(days => abs(hashtext(c.id::text)) % 60, hours => 1) AS at) f
  WHERE c.state = 'open';
ALTER TABLE m16.tracked_finding ADD PRIMARY KEY (finding_id);

CREATE TABLE m16.task AS
  SELECT uuidv7() AS id, zone_id, subject_id, min(due_at) AS due_at, count(*)::int AS open_count
  FROM m16.tracked_finding WHERE severity IN ('critical', 'high') AND NOT is_covered GROUP BY zone_id, subject_id;
ALTER TABLE m16.task ADD PRIMARY KEY (id);
CREATE UNIQUE INDEX task_key ON m16.task (zone_id, subject_id);
UPDATE m16.tracked_finding tf SET task_id = k.id
FROM m16.task k WHERE k.zone_id = tf.zone_id AND k.subject_id = tf.subject_id AND tf.severity IN ('critical', 'high') AND NOT tf.is_covered;
CREATE INDEX tracked_finding_subject ON m16.tracked_finding (subject_id);
CREATE INDEX tracked_finding_task ON m16.tracked_finding (task_id) WHERE task_id IS NOT NULL;

-- what a trial keeps for each weakness: its score and level now, and under the formula that is tried
CREATE TABLE m16.trial_weakness (weakness_id uuid PRIMARY KEY, old_score smallint NOT NULL, new_score smallint NOT NULL,
                                 old_rank smallint NOT NULL, new_rank smallint NOT NULL, factors jsonb NOT NULL);
RESET ROLE;
VACUUM (ANALYZE) m16.tracked_finding;
ANALYZE m16.task;
