-- D4 (MODEL-Q06, MODEL-Q07): an outbox table read by several subscribers, each from several processes.
\set ON_ERROR_STOP 1
DROP SCHEMA IF EXISTS m4 CASCADE;
CREATE SCHEMA m4;

-- what changes: 2,000 rows, so that the same row is changed again and again and ordering shows
CREATE TABLE m4.thing (id uuid PRIMARY KEY DEFAULT uuidv7(), n int UNIQUE NOT NULL, version int NOT NULL DEFAULT 0);
INSERT INTO m4.thing (n) SELECT g FROM generate_series(1, 2000) g;

CREATE TABLE m4.outbox_event (
  id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  name text NOT NULL, entity_kind text NOT NULL, entity_id uuid NOT NULL, entity_version int NOT NULL,
  occurred_at timestamptz NOT NULL DEFAULT clock_timestamp(),
  xid xid8 NOT NULL DEFAULT pg_current_xact_id(),   -- only the "remember where I read to" readers use it
  payload jsonb NOT NULL
);
CREATE INDEX outbox_event_xid ON m4.outbox_event (xid, id);

-- who wants which event; the writer copies it into one delivery row per subscriber
CREATE TABLE m4.subscription (event_name text NOT NULL, subscriber text NOT NULL, PRIMARY KEY (event_name, subscriber));
INSERT INTO m4.subscription VALUES
  ('e1', 's1'),
  ('e3', 's1'), ('e3', 's2'), ('e3', 's3'),
  ('e5', 's1'), ('e5', 's2'), ('e5', 's3'), ('e5', 's4'), ('e5', 's5');

CREATE TABLE m4.outbox_delivery (
  event_id bigint NOT NULL, subscriber text NOT NULL,
  status text NOT NULL DEFAULT 'pending' CHECK (status IN ('pending', 'done', 'failed')),
  attempts int NOT NULL DEFAULT 0, next_attempt_at timestamptz NOT NULL DEFAULT now(), last_error text,
  processed_at timestamptz,
  PRIMARY KEY (subscriber, event_id)
);
CREATE INDEX outbox_delivery_pending ON m4.outbox_delivery (subscriber, event_id) WHERE status = 'pending';

CREATE FUNCTION m4.publish(p_name text, p_kind text, p_id uuid, p_version int, p_payload jsonb) RETURNS bigint
LANGUAGE sql AS $$
  WITH e AS (INSERT INTO m4.outbox_event (name, entity_kind, entity_id, entity_version, payload)
             VALUES (p_name, p_kind, p_id, p_version, p_payload) RETURNING id, name),
       d AS (INSERT INTO m4.outbox_delivery (event_id, subscriber)
             SELECT e.id, s.subscriber FROM e JOIN m4.subscription s ON s.event_name = e.name RETURNING 1)
  SELECT id FROM e
$$;

-- what a subscriber does with an event. applied has no key on purpose: a delivery handled twice shows as two rows.
CREATE TABLE m4.applied (subscriber text NOT NULL, event_id bigint NOT NULL, poller int NOT NULL, at timestamptz NOT NULL DEFAULT clock_timestamp());
CREATE TABLE m4.projection (subscriber text NOT NULL, entity_id uuid NOT NULL, version int NOT NULL, PRIMARY KEY (subscriber, entity_id));

CREATE FUNCTION m4.handle(p_subscriber text, p_ids bigint[]) RETURNS void LANGUAGE sql AS $$
  INSERT INTO m4.applied SELECT p_subscriber, unnest(p_ids), pg_backend_pid();
  -- DC-52: of the events of one entity in the batch only the last is applied, and never over a newer one
  INSERT INTO m4.projection (subscriber, entity_id, version)
    SELECT DISTINCT ON (e.entity_id) p_subscriber, e.entity_id, e.entity_version
    FROM m4.outbox_event e WHERE e.id = ANY (p_ids) ORDER BY e.entity_id, e.entity_version DESC
  ON CONFLICT (subscriber, entity_id) DO UPDATE SET version = EXCLUDED.version WHERE m4.projection.version < EXCLUDED.version;
$$;

-- one poll: take a batch nobody else holds, handle it, mark it done. One transaction.
CREATE FUNCTION m4.poll(p_subscriber text, p_batch int) RETURNS int LANGUAGE plpgsql AS $$
DECLARE ids bigint[];
BEGIN
  SELECT array_agg(event_id) INTO ids FROM (
    SELECT event_id FROM m4.outbox_delivery
    WHERE subscriber = p_subscriber AND status = 'pending' AND next_attempt_at <= now()
    ORDER BY event_id LIMIT p_batch FOR UPDATE SKIP LOCKED) b;
  IF ids IS NULL THEN RETURN 0; END IF;
  PERFORM m4.handle(p_subscriber, ids);
  UPDATE m4.outbox_delivery SET status = 'done', attempts = attempts + 1, processed_at = clock_timestamp()
  WHERE subscriber = p_subscriber AND event_id = ANY (ids);
  RETURN cardinality(ids);
END $$;

-- the same, but a finished delivery is removed instead of kept
CREATE FUNCTION m4.poll_delete(p_subscriber text, p_batch int) RETURNS int LANGUAGE plpgsql AS $$
DECLARE ids bigint[];
BEGIN
  SELECT array_agg(event_id) INTO ids FROM (
    SELECT event_id FROM m4.outbox_delivery
    WHERE subscriber = p_subscriber AND status = 'pending' AND next_attempt_at <= now()
    ORDER BY event_id LIMIT p_batch FOR UPDATE SKIP LOCKED) b;
  IF ids IS NULL THEN RETURN 0; END IF;
  PERFORM m4.handle(p_subscriber, ids);
  DELETE FROM m4.outbox_delivery WHERE subscriber = p_subscriber AND event_id = ANY (ids);
  RETURN cardinality(ids);
END $$;

-- the same poll with each step timed, to see where the time goes (d4-run.sh, part 3)
CREATE UNLOGGED TABLE m4.timing (n bigserial, variant text, claim_ms float8, handle_ms float8, finish_ms float8);
CREATE FUNCTION m4.poll_timed(p_subscriber text, p_batch int, p_delete boolean) RETURNS int LANGUAGE plpgsql AS $$
DECLARE ids bigint[]; t0 timestamptz := clock_timestamp(); t1 timestamptz; t2 timestamptz;
BEGIN
  SELECT array_agg(event_id) INTO ids FROM (
    SELECT event_id FROM m4.outbox_delivery
    WHERE subscriber = p_subscriber AND status = 'pending' AND next_attempt_at <= now()
    ORDER BY event_id LIMIT p_batch FOR UPDATE SKIP LOCKED) b;
  IF ids IS NULL THEN RETURN 0; END IF;
  t1 := clock_timestamp();
  PERFORM m4.handle(p_subscriber, ids);
  t2 := clock_timestamp();
  IF p_delete THEN
    DELETE FROM m4.outbox_delivery WHERE subscriber = p_subscriber AND event_id = ANY (ids);
  ELSE
    UPDATE m4.outbox_delivery SET status = 'done', attempts = attempts + 1, processed_at = clock_timestamp()
    WHERE subscriber = p_subscriber AND event_id = ANY (ids);
  END IF;
  INSERT INTO m4.timing (variant, claim_ms, handle_ms, finish_ms) VALUES (CASE WHEN p_delete THEN 'deleted' ELSE 'kept' END,
    extract(epoch FROM t1 - t0) * 1000, extract(epoch FROM t2 - t1) * 1000, extract(epoch FROM clock_timestamp() - t2) * 1000);
  RETURN cardinality(ids);
END $$;

-- the other design: no delivery rows, each subscriber remembers where it read to
CREATE TABLE m4.reader_offset (subscriber text PRIMARY KEY, last_id bigint NOT NULL DEFAULT 0, last_xid xid8 NOT NULL DEFAULT '0');
CREATE TABLE m4.seen (subscriber text NOT NULL, event_id bigint NOT NULL);

-- (a) as it is usually written first: remember the highest number read
CREATE FUNCTION m4.read_by_number(p_subscriber text, p_name text, p_batch int) RETURNS int LANGUAGE plpgsql AS $$
DECLARE v_last bigint; ids bigint[];
BEGIN
  SELECT last_id INTO v_last FROM m4.reader_offset WHERE subscriber = p_subscriber FOR UPDATE;
  SELECT array_agg(id ORDER BY id) INTO ids FROM (
    SELECT id FROM m4.outbox_event WHERE id > v_last AND name = p_name ORDER BY id LIMIT p_batch) b;
  IF ids IS NULL THEN RETURN 0; END IF;
  INSERT INTO m4.seen SELECT p_subscriber, unnest(ids);
  UPDATE m4.reader_offset SET last_id = ids[cardinality(ids)] WHERE subscriber = p_subscriber;
  RETURN cardinality(ids);
END $$;

-- (b) the repair: order by (transaction, number) and stop before the oldest transaction still running
CREATE FUNCTION m4.read_by_xid(p_subscriber text, p_name text, p_batch int) RETURNS int LANGUAGE plpgsql AS $$
DECLARE v_last bigint; v_xid xid8; horizon xid8 := pg_snapshot_xmin(pg_current_snapshot()); ids bigint[]; last_row record;
BEGIN
  SELECT last_id, last_xid INTO v_last, v_xid FROM m4.reader_offset WHERE subscriber = p_subscriber FOR UPDATE;
  SELECT array_agg(id ORDER BY xid, id) INTO ids FROM (
    SELECT id, xid FROM m4.outbox_event
    WHERE (xid, id) > (v_xid, v_last) AND xid < horizon AND name = p_name ORDER BY xid, id LIMIT p_batch) b;
  IF ids IS NULL THEN RETURN 0; END IF;
  INSERT INTO m4.seen SELECT p_subscriber, unnest(ids);
  SELECT id, xid INTO last_row FROM m4.outbox_event WHERE id = ids[cardinality(ids)];
  UPDATE m4.reader_offset SET last_id = last_row.id, last_xid = last_row.xid WHERE subscriber = p_subscriber;
  RETURN cardinality(ids);
END $$;
