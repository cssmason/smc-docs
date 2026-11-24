-- D2 (AUDIT-Q13, AUDIT-Q14): the audit hash chain, as ADR 0007 describes it and on a table partitioned by month.
\set ON_ERROR_STOP 1
DROP SCHEMA IF EXISTS m2 CASCADE;
CREATE SCHEMA m2;

-- what one record hashes: every column in a fixed order, then the previous hash
CREATE FUNCTION m2.record_hash(seq bigint, occurred_at timestamptz, actor text, operation text, target_kind text,
                               target_id uuid, zone_id uuid, changes jsonb, prev_hash bytea) RETURNS bytea
LANGUAGE sql IMMUTABLE AS $$
  SELECT sha256(convert_to(concat_ws(E'\x1f', seq, (extract(epoch FROM occurred_at) * 1000000)::bigint, actor, operation,
                                     coalesce(target_kind, ''), coalesce(target_id::text, ''), coalesce(zone_id::text, ''),
                                     coalesce(changes::text, '')), 'UTF8') || prev_hash)
$$;

-- ---------- A: one table, a trigger gives the number and the hash, under a transaction-level advisory lock (ADR 0007)
CREATE TABLE m2.audit_a (
  seq bigint PRIMARY KEY, occurred_at timestamptz NOT NULL, actor text NOT NULL, operation text NOT NULL,
  target_kind text, target_id uuid, zone_id uuid, changes jsonb,
  prev_hash bytea NOT NULL, hash_alg text NOT NULL, hash bytea NOT NULL
);
CREATE FUNCTION m2.audit_a_chain() RETURNS trigger LANGUAGE plpgsql AS $$
DECLARE tail record;
BEGIN
  PERFORM pg_advisory_xact_lock(770007);
  SELECT a.seq, a.hash INTO tail FROM m2.audit_a a ORDER BY a.seq DESC LIMIT 1;
  NEW.seq := coalesce(tail.seq, 0) + 1;
  NEW.occurred_at := clock_timestamp();
  NEW.prev_hash := coalesce(tail.hash, '\x00'::bytea);
  NEW.hash_alg := 'sha256';
  NEW.hash := m2.record_hash(NEW.seq, NEW.occurred_at, NEW.actor, NEW.operation, NEW.target_kind, NEW.target_id, NEW.zone_id, NEW.changes, NEW.prev_hash);
  RETURN NEW;
END $$;
CREATE TRIGGER chain BEFORE INSERT ON m2.audit_a FOR EACH ROW EXECUTE FUNCTION m2.audit_a_chain();
CREATE FUNCTION m2.append_only() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN RAISE EXCEPTION 'audit records are append-only' USING ERRCODE = 'restrict_violation'; END $$;
CREATE TRIGGER no_change BEFORE UPDATE OR DELETE ON m2.audit_a FOR EACH ROW EXECUTE FUNCTION m2.append_only();
CREATE TRIGGER no_truncate BEFORE TRUNCATE ON m2.audit_a FOR EACH STATEMENT EXECUTE FUNCTION m2.append_only();

-- ---------- B: partitioned by month; one row holds the tail, and locking it is the queue
CREATE TABLE m2.audit_b (
  seq bigint NOT NULL, occurred_at timestamptz NOT NULL, actor text NOT NULL, operation text NOT NULL,
  target_kind text, target_id uuid, zone_id uuid, changes jsonb,
  prev_hash bytea NOT NULL, hash_alg text NOT NULL, hash bytea NOT NULL,
  PRIMARY KEY (seq, occurred_at)
) PARTITION BY RANGE (occurred_at);
CREATE TABLE m2.audit_b_y2026m10 PARTITION OF m2.audit_b FOR VALUES FROM ('2026-10-01+00') TO ('2026-11-01+00');
CREATE TABLE m2.audit_b_y2026m11 PARTITION OF m2.audit_b FOR VALUES FROM ('2026-11-01+00') TO ('2026-12-01+00');
CREATE TABLE m2.audit_b_y2026m12 PARTITION OF m2.audit_b FOR VALUES FROM ('2026-12-01+00') TO ('2027-01-01+00');
CREATE TABLE m2.audit_head (only_row boolean PRIMARY KEY DEFAULT true CHECK (only_row), last_seq bigint NOT NULL, last_hash bytea NOT NULL);
INSERT INTO m2.audit_head VALUES (true, 0, '\x00');
-- the only way in. "at" exists for the test of the month boundary; the real function takes the time after the lock.
CREATE FUNCTION m2.audit_write(p_actor text, p_operation text, p_target_kind text, p_target_id uuid, p_zone_id uuid,
                               p_changes jsonb, p_at timestamptz DEFAULT NULL) RETURNS bigint
LANGUAGE plpgsql SECURITY DEFINER SET search_path = pg_catalog, pg_temp AS $$
DECLARE head record; v_at timestamptz; v_hash bytea;
BEGIN
  SELECT last_seq, last_hash INTO head FROM m2.audit_head FOR UPDATE;   -- waits here; held until commit
  v_at := coalesce(p_at, clock_timestamp());
  v_hash := m2.record_hash(head.last_seq + 1, v_at, p_actor, p_operation, p_target_kind, p_target_id, p_zone_id, p_changes, head.last_hash);
  INSERT INTO m2.audit_b VALUES (head.last_seq + 1, v_at, p_actor, p_operation, p_target_kind, p_target_id, p_zone_id, p_changes, head.last_hash, 'sha256', v_hash);
  UPDATE m2.audit_head SET last_seq = head.last_seq + 1, last_hash = v_hash;
  RETURN head.last_seq + 1;
END $$;
CREATE TRIGGER no_change BEFORE UPDATE OR DELETE ON m2.audit_b FOR EACH ROW EXECUTE FUNCTION m2.append_only();

-- the first record that does not follow from the one before it; null when the chain holds
CREATE FUNCTION m2.verify(tbl regclass, from_seq bigint DEFAULT 1, from_hash bytea DEFAULT '\x00') RETURNS bigint
LANGUAGE plpgsql AS $$
DECLARE bad bigint;
BEGIN
  EXECUTE format($q$
    SELECT min(seq) FROM (
      SELECT seq, hash, prev_hash,
             lag(hash, 1, $2) OVER (ORDER BY seq) AS expected_prev,
             lag(seq, 1, $1 - 1) OVER (ORDER BY seq) AS before_seq,
             m2.record_hash(seq, occurred_at, actor, operation, target_kind, target_id, zone_id, changes, prev_hash) AS recomputed
      FROM %s WHERE seq >= $1) c
    WHERE prev_hash <> expected_prev OR hash <> recomputed OR seq <> before_seq + 1 $q$, tbl)
  INTO bad USING from_seq, from_hash;
  RETURN bad;
END $$;

-- a business table, so that one transaction is "change a row, then write the audit record"
CREATE TABLE m2.thing (id int PRIMARY KEY, n int NOT NULL DEFAULT 0);
INSERT INTO m2.thing SELECT g FROM generate_series(1, 10000) g;
