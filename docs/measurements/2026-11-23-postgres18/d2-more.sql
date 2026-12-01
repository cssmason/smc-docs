-- D2, second part: two more ways to keep the tail on a partitioned table.
\set ON_ERROR_STOP 1
DROP TABLE IF EXISTS m2.audit_c CASCADE; DROP FUNCTION IF EXISTS m2.audit_c_time();
-- C: the tail row again, but the queue is an advisory lock instead of a lock on that row
CREATE TABLE m2.audit_c2 (LIKE m2.audit_b INCLUDING DEFAULTS, PRIMARY KEY (seq, occurred_at)) PARTITION BY RANGE (occurred_at);
CREATE TABLE m2.audit_c2_y2026m11 PARTITION OF m2.audit_c2 FOR VALUES FROM ('2026-11-01+00') TO ('2026-12-01+00');
CREATE TABLE m2.audit_c2_y2026m12 PARTITION OF m2.audit_c2 FOR VALUES FROM ('2026-12-01+00') TO ('2027-01-01+00');
CREATE TABLE m2.audit_head_c (only_row boolean PRIMARY KEY DEFAULT true CHECK (only_row), last_seq bigint NOT NULL, last_hash bytea NOT NULL);
INSERT INTO m2.audit_head_c VALUES (true, 0, '\x00');
CREATE FUNCTION m2.audit_write_c(p_actor text, p_operation text, p_changes jsonb) RETURNS bigint
LANGUAGE plpgsql SECURITY DEFINER SET search_path = pg_catalog, pg_temp AS $$
DECLARE head record; v_at timestamptz; v_hash bytea;
BEGIN
  PERFORM pg_advisory_xact_lock(770008);
  SELECT last_seq, last_hash INTO head FROM m2.audit_head_c;
  v_at := clock_timestamp();
  v_hash := m2.record_hash(head.last_seq + 1, v_at, p_actor, p_operation, NULL, NULL, NULL, p_changes, head.last_hash);
  INSERT INTO m2.audit_c2 VALUES (head.last_seq + 1, v_at, p_actor, p_operation, NULL, NULL, NULL, p_changes, head.last_hash, 'sha256', v_hash);
  UPDATE m2.audit_head_c SET last_seq = head.last_seq + 1, last_hash = v_hash;
  RETURN head.last_seq + 1;
END $$;

-- D: no tail row. The queue is an advisory lock; the tail is read from the table itself, looking only at the
-- partitions of the last two months. Sixty monthly partitions, to see what five years of them cost.
CREATE TABLE m2.audit_d (LIKE m2.audit_b INCLUDING DEFAULTS, PRIMARY KEY (seq, occurred_at)) PARTITION BY RANGE (occurred_at);
DO $$
DECLARE m date := '2022-01-01';
BEGIN
  WHILE m < '2027-01-01' LOOP
    EXECUTE format('CREATE TABLE m2.audit_d_y%sm%s PARTITION OF m2.audit_d FOR VALUES FROM (%L) TO (%L)',
                   to_char(m, 'YYYY'), to_char(m, 'MM'), m::text || '+00', (m + interval '1 month')::date::text || '+00');
    m := (m + interval '1 month')::date;
  END LOOP;
END $$;
CREATE FUNCTION m2.audit_write_d(p_actor text, p_operation text, p_changes jsonb) RETURNS bigint
LANGUAGE plpgsql SECURITY DEFINER SET search_path = pg_catalog, pg_temp AS $$
DECLARE tail record; v_at timestamptz; v_from timestamptz; v_seq bigint; v_prev bytea; v_hash bytea;
BEGIN
  PERFORM pg_advisory_xact_lock(770010);
  v_at := clock_timestamp();
  v_from := v_at - interval '62 days';
  SELECT d.seq, d.hash INTO tail FROM m2.audit_d d WHERE d.occurred_at >= v_from ORDER BY d.seq DESC LIMIT 1;
  IF NOT FOUND THEN   -- nothing in two months: look at everything
    SELECT d.seq, d.hash INTO tail FROM m2.audit_d d ORDER BY d.seq DESC LIMIT 1;
  END IF;
  v_seq := coalesce(tail.seq, 0) + 1; v_prev := coalesce(tail.hash, '\x00'::bytea);
  v_hash := m2.record_hash(v_seq, v_at, p_actor, p_operation, NULL, NULL, NULL, p_changes, v_prev);
  INSERT INTO m2.audit_d VALUES (v_seq, v_at, p_actor, p_operation, NULL, NULL, NULL, p_changes, v_prev, 'sha256', v_hash);
  RETURN v_seq;
END $$;
