-- D5 (MODEL-Q01): the shared part of a finding kept in one table of core; the modules that produce findings
-- register them in bulk through a function. 2,000,000 findings on 200,000 assets in 400 zones to start with.
\set ON_ERROR_STOP 1
DROP SCHEMA IF EXISTS m5 CASCADE;
DROP ROLE IF EXISTS m5_vuln; DROP ROLE IF EXISTS m5_owner;
CREATE ROLE m5_owner NOLOGIN; CREATE ROLE m5_vuln NOLOGIN;
CREATE SCHEMA m5 AUTHORIZATION m5_owner;
GRANT USAGE ON SCHEMA m5 TO m5_vuln;
SET ROLE m5_owner;

CREATE TABLE m5.zone (id uuid PRIMARY KEY DEFAULT uuidv7(), n int NOT NULL UNIQUE);
INSERT INTO m5.zone (n) SELECT g FROM generate_series(0, 399) g;
CREATE TABLE m5.asset (id uuid PRIMARY KEY DEFAULT uuidv7(), n int NOT NULL UNIQUE, zone_id uuid NOT NULL REFERENCES m5.zone);
INSERT INTO m5.asset (n, zone_id) SELECT g, z.id FROM generate_series(0, 199999) g JOIN m5.zone z ON z.n = g % 400;
-- what a finding is about (a weakness); it lives in another module, so there is no foreign key to it
CREATE TABLE m5.subject (n int PRIMARY KEY, id uuid NOT NULL DEFAULT uuidv7());
INSERT INTO m5.subject (n) SELECT g FROM generate_series(0, 4999) g;
ANALYZE m5.zone; ANALYZE m5.asset; ANALYZE m5.subject;

CREATE TABLE m5.finding (
  id uuid PRIMARY KEY DEFAULT uuidv7(),
  kind text NOT NULL, dedup_key text NOT NULL, title text NOT NULL,
  zone_id uuid NOT NULL REFERENCES m5.zone, asset_id uuid REFERENCES m5.asset,
  subject_kind text NOT NULL, subject_id uuid NOT NULL, data_source_id uuid NOT NULL,
  state text NOT NULL DEFAULT 'open' CHECK (state IN ('open', 'resolved')),
  reported_severity text, severity text,
  disposition text NOT NULL DEFAULT 'none', disposition_ref uuid,
  first_seen_at timestamptz NOT NULL DEFAULT now(), last_seen_at timestamptz NOT NULL DEFAULT now(), resolved_at timestamptz,
  created_at timestamptz NOT NULL DEFAULT now(), updated_at timestamptz NOT NULL DEFAULT now(), version int NOT NULL DEFAULT 1,
  CONSTRAINT finding_kind_dedup_key_key UNIQUE (kind, dedup_key)
);

-- finding number g: asset g mod 200,000 and one of 5,000 weaknesses; the key is "asset : weakness : where", as MODEL-Q03 proposes
CREATE FUNCTION m5.sample(p_from int, p_to int)
RETURNS TABLE (dedup_key text, title text, zone_id uuid, asset_id uuid, subject_id uuid, reported_severity text)
LANGUAGE sql STABLE AS $$
  SELECT a.id::text || ':CVE-2026-' || lpad(w.n::text, 5, '0') || ':tcp/443',
         'Example library before 3.4.2: out-of-bounds read while checking a certificate name (' || g || ')',
         a.zone_id, a.id, w.id, (ARRAY['critical', 'high', 'medium', 'low'])[1 + g % 4]
  FROM generate_series(p_from, p_to) g
  JOIN m5.asset a ON a.n = g % 200000
  JOIN m5.subject w ON w.n = ((g / 200000) * 131 + (g % 200000) * 7) % 5000
$$;

INSERT INTO m5.finding (kind, dedup_key, title, zone_id, asset_id, subject_kind, subject_id, data_source_id, reported_severity, severity,
                        first_seen_at, last_seen_at, created_at, updated_at)
SELECT 'vuln', s.dedup_key, s.title, s.zone_id, s.asset_id, 'weakness', s.subject_id, '00000000-0000-7000-8000-000000000001', s.reported_severity, s.reported_severity,
       now() - interval '30 days', now() - interval '1 day', now() - interval '30 days', now() - interval '30 days'
FROM m5.sample(1, 2000000) s;
CREATE INDEX finding_asset_id_idx ON m5.finding (asset_id);
CREATE INDEX finding_zone_list_idx ON m5.finding (zone_id, state, severity, id);
CREATE INDEX finding_subject_idx ON m5.finding (subject_kind, subject_id);

-- the function the producing modules call. It runs as the owner; the caller cannot write the table itself.
CREATE FUNCTION m5.register_findings(p_kind text, p_source uuid, p_keys text[], p_titles text[], p_zones uuid[],
                                     p_assets uuid[], p_subjects uuid[], p_severities text[])
RETURNS TABLE (dedup_key text, id uuid, is_new boolean)
LANGUAGE sql SECURITY DEFINER SET search_path = pg_catalog, pg_temp AS $$
  INSERT INTO m5.finding AS f (kind, dedup_key, title, zone_id, asset_id, subject_kind, subject_id, data_source_id, reported_severity)
  SELECT p_kind, r.k, r.t, r.z, r.a, 'weakness', r.s, p_source, r.sev
  FROM unnest(p_keys, p_titles, p_zones, p_assets, p_subjects, p_severities) AS r(k, t, z, a, s, sev)
  ON CONFLICT (kind, dedup_key) DO UPDATE SET
    last_seen_at = now(), title = EXCLUDED.title, reported_severity = EXCLUDED.reported_severity, state = 'open', resolved_at = NULL,
    version = f.version + CASE WHEN (f.title, f.reported_severity, f.state) IS DISTINCT FROM (EXCLUDED.title, EXCLUDED.reported_severity, 'open') THEN 1 ELSE 0 END,
    updated_at = CASE WHEN (f.title, f.reported_severity, f.state) IS DISTINCT FROM (EXCLUDED.title, EXCLUDED.reported_severity, 'open') THEN now() ELSE f.updated_at END
  RETURNING f.dedup_key, f.id, f.created_at = now()
$$;
-- the same, the rows passed as one JSON array
CREATE FUNCTION m5.register_findings_json(p_kind text, p_source uuid, p_rows jsonb)
RETURNS TABLE (dedup_key text, id uuid, is_new boolean)
LANGUAGE sql SECURITY DEFINER SET search_path = pg_catalog, pg_temp AS $$
  INSERT INTO m5.finding AS f (kind, dedup_key, title, zone_id, asset_id, subject_kind, subject_id, data_source_id, reported_severity)
  SELECT p_kind, r.dedup_key, r.title, r.zone_id, r.asset_id, 'weakness', r.subject_id, p_source, r.reported_severity
  FROM jsonb_to_recordset(p_rows) AS r(dedup_key text, title text, zone_id uuid, asset_id uuid, subject_id uuid, reported_severity text)
  ON CONFLICT (kind, dedup_key) DO UPDATE SET
    last_seen_at = now(), title = EXCLUDED.title, reported_severity = EXCLUDED.reported_severity, state = 'open', resolved_at = NULL,
    version = f.version + CASE WHEN (f.title, f.reported_severity, f.state) IS DISTINCT FROM (EXCLUDED.title, EXCLUDED.reported_severity, 'open') THEN 1 ELSE 0 END,
    updated_at = CASE WHEN (f.title, f.reported_severity, f.state) IS DISTINCT FROM (EXCLUDED.title, EXCLUDED.reported_severity, 'open') THEN now() ELSE f.updated_at END
  RETURNING f.dedup_key, f.id, f.created_at = now()
$$;
-- the same as the first, but a finding seen again with nothing changed is written only when it was last seen over an hour ago
CREATE FUNCTION m5.register_findings_lazy(p_kind text, p_source uuid, p_keys text[], p_titles text[], p_zones uuid[],
                                          p_assets uuid[], p_subjects uuid[], p_severities text[])
RETURNS TABLE (dedup_key text, id uuid, is_new boolean)
LANGUAGE sql SECURITY DEFINER SET search_path = pg_catalog, pg_temp AS $$
  INSERT INTO m5.finding AS f (kind, dedup_key, title, zone_id, asset_id, subject_kind, subject_id, data_source_id, reported_severity)
  SELECT p_kind, r.k, r.t, r.z, r.a, 'weakness', r.s, p_source, r.sev
  FROM unnest(p_keys, p_titles, p_zones, p_assets, p_subjects, p_severities) AS r(k, t, z, a, s, sev)
  ON CONFLICT (kind, dedup_key) DO UPDATE SET
    last_seen_at = now(), title = EXCLUDED.title, reported_severity = EXCLUDED.reported_severity, state = 'open', resolved_at = NULL,
    version = f.version + CASE WHEN (f.title, f.reported_severity, f.state) IS DISTINCT FROM (EXCLUDED.title, EXCLUDED.reported_severity, 'open') THEN 1 ELSE 0 END,
    updated_at = CASE WHEN (f.title, f.reported_severity, f.state) IS DISTINCT FROM (EXCLUDED.title, EXCLUDED.reported_severity, 'open') THEN now() ELSE f.updated_at END
  WHERE f.last_seen_at < now() - interval '1 hour'
     OR (f.title, f.reported_severity, f.state) IS DISTINCT FROM (EXCLUDED.title, EXCLUDED.reported_severity, 'open')
  RETURNING f.dedup_key, f.id, f.created_at = now()
$$;
-- one finding per call, as code that saves row by row would do
CREATE FUNCTION m5.register_finding(p_kind text, p_source uuid, p_key text, p_title text, p_zone uuid, p_asset uuid, p_subject uuid, p_severity text)
RETURNS uuid LANGUAGE sql SECURITY DEFINER SET search_path = pg_catalog, pg_temp AS $$
  SELECT id FROM m5.register_findings(p_kind, p_source, ARRAY[p_key], ARRAY[p_title], ARRAY[p_zone], ARRAY[p_asset], ARRAY[p_subject], ARRAY[p_severity])
$$;
REVOKE ALL ON FUNCTION m5.register_findings, m5.register_findings_json, m5.register_findings_lazy, m5.register_finding FROM PUBLIC;
GRANT EXECUTE ON FUNCTION m5.register_findings, m5.register_findings_json, m5.register_findings_lazy, m5.register_finding TO m5_vuln;

-- what the calling module holds before it calls: batches of rows, as arrays and as JSON
CREATE UNLOGGED TABLE m5.payload (batch int PRIMARY KEY, k text[], t text[], z uuid[], a uuid[], s uuid[], sev text[], j jsonb);
GRANT SELECT ON m5.payload, m5.subject, m5.asset TO m5_vuln;
CREATE FUNCTION m5.load_batch(p_batch int, p_first int, p_size int) RETURNS void LANGUAGE sql AS $$
  INSERT INTO m5.payload
  SELECT p_batch, array_agg(s.dedup_key), array_agg(s.title), array_agg(s.zone_id), array_agg(s.asset_id), array_agg(s.subject_id), array_agg(s.reported_severity),
         jsonb_agg(jsonb_build_object('dedup_key', s.dedup_key, 'title', s.title, 'zone_id', s.zone_id, 'asset_id', s.asset_id, 'subject_id', s.subject_id, 'reported_severity', s.reported_severity))
  FROM m5.sample(p_first, p_first + p_size - 1) s;
$$;
CREATE FUNCTION m5.load_payload(p_first int, p_batches int, p_size int) RETURNS void LANGUAGE sql AS $$
  TRUNCATE m5.payload;
  SELECT m5.load_batch(b, p_first + b * p_size, p_size) FROM generate_series(0, p_batches - 1) b;
$$;
RESET ROLE;
VACUUM (ANALYZE) m5.finding;
