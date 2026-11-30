-- D3 (AUDIT-Q04, AUDIT-Q05): how to store the record of a read of sensitive data.
\set ON_ERROR_STOP 1
DROP SCHEMA IF EXISTS m3 CASCADE;
CREATE SCHEMA m3;
-- R1: the objects of a read in one array column, a GIN index to ask "who saw this object"
CREATE TABLE m3.read_array (
  id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY, occurred_at timestamptz NOT NULL DEFAULT clock_timestamp(),
  actor text NOT NULL, operation text NOT NULL, target_kind text NOT NULL, zone_id uuid,
  target_ids uuid[] NOT NULL, filter jsonb
);
CREATE INDEX read_array_targets ON m3.read_array USING gin (target_ids);
-- R2: one row per object in a second table, a btree to ask the same question
CREATE TABLE m3.read_head (
  id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY, occurred_at timestamptz NOT NULL DEFAULT clock_timestamp(),
  actor text NOT NULL, operation text NOT NULL, target_kind text NOT NULL, zone_id uuid, filter jsonb
);
CREATE TABLE m3.read_target (read_id bigint NOT NULL, target_id uuid NOT NULL, PRIMARY KEY (target_id, read_id));
-- R3: a list records only its condition and how many rows it returned
CREATE TABLE m3.read_condition (
  id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY, occurred_at timestamptz NOT NULL DEFAULT clock_timestamp(),
  actor text NOT NULL, operation text NOT NULL, target_kind text NOT NULL, zone_id uuid, filter jsonb, returned int
);
-- 100,000 objects to read from
CREATE TABLE m3.object (n int PRIMARY KEY, id uuid NOT NULL DEFAULT uuidv7());
INSERT INTO m3.object (n) SELECT g FROM generate_series(1, 100000) g;
-- one page of a list: 50 consecutive objects starting at a random place
CREATE FUNCTION m3.page(start int) RETURNS uuid[] LANGUAGE sql STABLE AS
$$ SELECT array_agg(id ORDER BY n) FROM m3.object WHERE n BETWEEN start AND start + 49 $$;
CREATE FUNCTION m3.write_r2(p_actor text, p_ids uuid[]) RETURNS void LANGUAGE sql AS $$
  WITH h AS (INSERT INTO m3.read_head (actor, operation, target_kind, filter)
             VALUES (p_actor, 'listFindings', 'finding', '{"severity":"high"}') RETURNING id)
  INSERT INTO m3.read_target SELECT h.id, t FROM h, unnest(p_ids) t
$$;
