-- D29 (FEAT-0040): the rules of a firewall, read to check them one by one. A stand-in for the table of FEAT-0019,
-- compliance.device_rule_source_record: the nine source columns of DC-113, the columns a rule is read into (lists as
-- jsonb), the common columns, the standard row policy by zone. 300 sets of rules, some 300,000 rules (MATRIX-Q22):
-- one device with 20,000, four with 5,000, 295 with 881. The zones, the scopes and the role are those of D16 (run
-- d16-run.sh first). Addresses are from the ranges kept for documentation only.
\set ON_ERROR_STOP 1
SET client_min_messages = warning;
DROP SCHEMA IF EXISTS m29 CASCADE;
CREATE SCHEMA m29;
GRANT USAGE ON SCHEMA m29 TO m16_module;

CREATE TABLE m29.device_rule_set (
  id uuid PRIMARY KEY DEFAULT uuidv7(),
  n int NOT NULL UNIQUE,
  zone_id uuid NOT NULL,
  rule_count int NOT NULL,
  collected_at timestamptz NOT NULL,
  UNIQUE (id, zone_id));
INSERT INTO m29.device_rule_set (n, zone_id, rule_count, collected_at)
SELECT n, z.id, CASE WHEN n = 1 THEN 20000 WHEN n <= 5 THEN 5000 ELSE 881 END, '2026-11-30 02:00+00'
FROM generate_series(1, 300) n JOIN (SELECT id, row_number() OVER (ORDER BY id) AS rn FROM m16.zone) z ON z.rn = 1 + (n * 3) % 1000;

-- one address a rule names, as the contract writes it (DeviceRuleAddress)
CREATE FUNCTION m29.addr(i int) RETURNS jsonb LANGUAGE sql IMMUTABLE AS $$
  SELECT CASE
    WHEN i % 100 < 3 THEN jsonb_build_object('kind', 'unreadable', 'text', 'grp-' || i % 977)
    WHEN i % 100 < 5 THEN jsonb_build_object('kind', 'fqdn', 'text', 'host' || i % 499 || '.example.com')
    WHEN i % 100 < 10 THEN jsonb_build_object('kind', 'range', 'from', '198.51.100.' || i % 120, 'to', '198.51.100.' || i % 120 + 8)
    WHEN i % 100 < 40 THEN jsonb_build_object('kind', 'cidr', 'cidr', '2001:db8:' || to_hex(i % 65536) || '::/64')
    WHEN i % 100 < 70 THEN jsonb_build_object('kind', 'cidr', 'cidr', '198.51.100.' || (i % 64) * 4 || '/30')
    WHEN i % 100 < 90 THEN jsonb_build_object('kind', 'cidr', 'cidr', '203.0.113.' || i % 256 || '/32')
    ELSE jsonb_build_object('kind', 'cidr', 'cidr', '192.0.2.' || (i % 16) * 16 || '/28') END $$;
-- one service a rule names (NetworkServiceRange)
CREATE FUNCTION m29.svc(i int) RETURNS jsonb LANGUAGE sql IMMUTABLE AS $$
  SELECT CASE
    WHEN i % 50 = 0 THEN jsonb_build_object('protocol', 'icmp')
    WHEN i % 10 = 1 THEN jsonb_build_object('protocol', 'udp', 'portFrom', 53 + i % 7 * 70, 'portTo', 53 + i % 7 * 70)
    WHEN i % 10 = 2 THEN jsonb_build_object('protocol', 'tcp', 'portFrom', 8000 + i % 40 * 10, 'portTo', 8009 + i % 40 * 10)
    ELSE jsonb_build_object('protocol', 'tcp', 'portFrom', (ARRAY[22, 80, 443, 1433, 3389, 8443, 5432, 25])[1 + i % 8],
                            'portTo', (ARRAY[22, 80, 443, 1433, 3389, 8443, 5432, 25])[1 + i % 8]) END $$;

CREATE TABLE m29.device_rule (
  id uuid PRIMARY KEY DEFAULT uuidv7(),
  data_source_id uuid NOT NULL,
  source_record_id text NOT NULL,
  source_updated_at timestamptz,
  first_seen_at timestamptz NOT NULL,
  last_seen_at timestamptz NOT NULL,
  source_gone_at timestamptz,
  ingest_run_id uuid,
  raw jsonb NOT NULL,
  raw_hash bytea NOT NULL,
  rule_set_id uuid NOT NULL,
  zone_id uuid NOT NULL,
  rule_key text NOT NULL,
  position int,
  name text,
  action text NOT NULL,
  source_action text,
  is_enabled boolean NOT NULL,
  source_zones jsonb NOT NULL,
  destination_zones jsonb NOT NULL,
  is_source_any boolean NOT NULL,
  source_addresses jsonb NOT NULL,
  is_destination_any boolean NOT NULL,
  destination_addresses jsonb NOT NULL,
  is_any_service boolean NOT NULL,
  services jsonb NOT NULL,
  unreadable_services jsonb NOT NULL,
  applications jsonb NOT NULL,
  is_source_negated boolean NOT NULL,
  is_destination_negated boolean NOT NULL,
  has_address_translation boolean NOT NULL,
  is_logged boolean,
  comment text,
  hit_count bigint,
  last_hit_at timestamptz,
  source_label text,
  destination_label text,
  service_label text,
  read_issues jsonb NOT NULL,
  match_hash bytea NOT NULL,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),
  version int NOT NULL DEFAULT 0,
  FOREIGN KEY (rule_set_id, zone_id) REFERENCES m29.device_rule_set (id, zone_id) ON UPDATE CASCADE);

-- h is a number that differs from rule to rule; the lists hold one to four addresses and one to six services
INSERT INTO m29.device_rule (data_source_id, source_record_id, source_updated_at, first_seen_at, last_seen_at, source_gone_at, ingest_run_id,
  raw, raw_hash, rule_set_id, zone_id, rule_key, position, name, action, source_action, is_enabled, source_zones, destination_zones,
  is_source_any, source_addresses, is_destination_any, destination_addresses, is_any_service, services, unreadable_services, applications,
  is_source_negated, is_destination_negated, has_address_translation, is_logged, comment, hit_count, last_hit_at,
  source_label, destination_label, service_label, read_issues, match_hash)
SELECT '00000000-0000-7000-8000-000000000029', 'fw-' || q.n || E'\x1f' || 'r-' || q.k, q.collected_at, q.collected_at - interval '90 days', q.collected_at,
       CASE WHEN q.h % 200 = 7 THEN q.collected_at - interval '7 days' END, '00000000-0000-7000-8000-000000002901',
       jsonb_build_object('deviceName', 'fw-' || q.n, 'ruleKey', 'r-' || q.k, 'position', q.k::text, 'name', 'rule ' || q.k, 'action', q.act,
         'sourceAddresses', q.src::text, 'destinationAddresses', q.dst::text, 'services', q.svc::text, 'isEnabled', 'yes', 'isLogged', 'yes',
         'comment', q.note, 'sourceZones', 'trust', 'destinationZones', 'untrust'),
       sha256(convert_to(q.n || ':' || q.k || ':' || q.h, 'UTF8')),
       q.id, q.zone_id, 'r-' || q.k, q.k, CASE WHEN q.h % 10 < 7 THEN 'rule ' || q.k END,
       CASE q.act WHEN 'permit' THEN 'allow' WHEN 'drop' THEN 'deny' ELSE q.act END, q.act, q.h % 100 >= 7,
       CASE WHEN q.h % 5 = 0 THEN '[]'::jsonb ELSE jsonb_build_array((ARRAY['trust', 'untrust', 'dmz', 'mgmt'])[1 + q.h % 4]) END,
       CASE WHEN q.h % 5 = 1 THEN '[]'::jsonb ELSE jsonb_build_array((ARRAY['untrust', 'dmz', 'trust', 'mgmt'])[1 + q.h % 4]) END,
       q.src_any, CASE WHEN q.src_any THEN '[]'::jsonb ELSE q.src END,
       q.dst_any, CASE WHEN q.dst_any THEN '[]'::jsonb ELSE q.dst END,
       q.svc_any, CASE WHEN q.svc_any THEN '[]'::jsonb ELSE q.svc END,
       CASE WHEN q.h % 33 = 5 AND NOT q.svc_any THEN jsonb_build_array('svc-grp-' || q.h % 211) ELSE '[]'::jsonb END, '[]'::jsonb,
       false, false, q.h % 25 = 3,
       CASE WHEN q.h % 20 = 11 THEN NULL ELSE q.h % 20 < 16 END,
       q.note, CASE WHEN q.h % 10 = 4 THEN NULL WHEN q.h % 20 < 3 THEN 0 ELSE 1 + q.h % 90000 END,
       CASE WHEN q.h % 10 = 4 OR q.h % 20 < 3 THEN NULL ELSE q.collected_at - make_interval(days => q.h % 200) END,
       CASE WHEN q.h % 5 < 2 THEN 'grp-app-' || q.h % 300 END, CASE WHEN q.h % 5 = 3 THEN 'grp-db-' || q.h % 120 END, CASE WHEN q.h % 7 = 2 THEN 'svc-web' END,
       (CASE WHEN NOT q.src_any AND q.src @> '[{"kind": "unreadable"}]' THEN '["source-unreadable"]' ELSE '[]' END)::jsonb
         || (CASE WHEN NOT q.dst_any AND q.dst @> '[{"kind": "unreadable"}]' THEN '["destination-unreadable"]' ELSE '[]' END)::jsonb
         || (CASE WHEN q.h % 33 = 5 AND NOT q.svc_any THEN '["service-unreadable"]' ELSE '[]' END)::jsonb,
       sha256(convert_to(q.src::text || q.dst::text || q.svc::text, 'UTF8'))
FROM (SELECT s.id, s.n, s.zone_id, s.collected_at, k, h,
             (ARRAY['allow', 'permit', 'allow', 'allow', 'allow', 'allow', 'drop', 'allow', 'deny', 'allow', 'allow', 'allow', 'nat-only'])[1 + h % 13] AS act,
             h % 12 = 5 AS src_any, h % 15 = 9 AS dst_any, h % 20 = 13 AS svc_any,
             (SELECT jsonb_agg(m29.addr(h / 7 + j * 131)) FROM generate_series(1, 1 + h % 4) j) AS src,
             (SELECT jsonb_agg(m29.addr(h / 11 + j * 257)) FROM generate_series(1, 1 + h / 4 % 4) j) AS dst,
             (SELECT jsonb_agg(m29.svc(h / 13 + j * 17)) FROM generate_series(1, 1 + h / 16 % 6) j) AS svc,
             CASE WHEN h % 20 < 14 THEN 'CHG-' || 1000 + h % 9000 || ' ' || (ARRAY['web', 'db access', 'vendor support', 'backup'])[1 + h % 4]
                  WHEN h % 20 < 17 THEN 'temp, ask the owner' END AS note
      FROM m29.device_rule_set s CROSS JOIN LATERAL generate_series(1, s.rule_count) k
      CROSS JOIN LATERAL (SELECT hashint4(s.n * 100003 + k) & 2147483647 AS h) x) q;

CREATE UNIQUE INDEX device_rule_source ON m29.device_rule (data_source_id, source_record_id);
CREATE INDEX device_rule_list ON m29.device_rule (rule_set_id, position, rule_key);
ALTER TABLE m29.device_rule ENABLE ROW LEVEL SECURITY;
CREATE POLICY in_scope ON m29.device_rule
  USING (zone_id = ANY ((SELECT string_to_array(current_setting('app.zones', true), ',')::uuid[])::uuid[]));

-- the three devices the run reads, each with the scopes of its callers: its own zone, 100 zones, every zone. The zone
-- of the device stands last in the list, the worst place for a search from the front.
CREATE TABLE m29.pick (label text PRIMARY KEY, rule_set_id uuid NOT NULL, zone_id uuid NOT NULL, page uuid[] NOT NULL);
INSERT INTO m29.pick
SELECT p.label, s.id, s.zone_id,
       ARRAY(SELECT id FROM m29.device_rule r WHERE r.rule_set_id = s.id AND r.position % (s.rule_count / 50) = 1 ORDER BY r.position LIMIT 50)
FROM (VALUES ('881', 6), ('5000', 2), ('20000', 1)) p(label, n) JOIN m29.device_rule_set s ON s.n = p.n;
CREATE TABLE m29.scope (label text, zones int, list text NOT NULL, PRIMARY KEY (label, zones));
INSERT INTO m29.scope
SELECT p.label, z.n, (SELECT string_agg(id::text, ',' ORDER BY ord) FROM
         (SELECT id, row_number() OVER (ORDER BY id) AS ord FROM m16.zone WHERE id <> p.zone_id ORDER BY id LIMIT z.n - 1) o) AS list
FROM m29.pick p CROSS JOIN (VALUES (100), (1000)) z(n);
UPDATE m29.scope s SET list = s.list || ',' || p.zone_id FROM m29.pick p WHERE p.label = s.label;
INSERT INTO m29.scope SELECT label, 1, zone_id::text FROM m29.pick;

-- the rules that count against a device for one control, one row for a rule (FEAT-0040): a stand-in for the result
-- (compliance.evaluation_result) and for the rows under it. Three results are kept, for the device with 20,000 rules:
-- 18,000 of its rules count against it, 2,000, and 200.
CREATE TABLE m29.result (id uuid PRIMARY KEY, label text UNIQUE, n int, zone_id uuid NOT NULL, rule_set_id uuid NOT NULL, UNIQUE (id, zone_id));
CREATE TABLE m29.result_rule (
  id uuid PRIMARY KEY DEFAULT uuidv7(),
  result_id uuid NOT NULL,
  zone_id uuid NOT NULL,
  rule_id uuid NOT NULL,
  rule_key text NOT NULL,
  rule_name text,
  position int,
  failed_checks smallint[] NOT NULL,
  undetermined_checks smallint[] NOT NULL,
  finding_id uuid,
  exception_request_id uuid,
  rate_effect text,
  mute_rule_id uuid,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),
  FOREIGN KEY (result_id, zone_id) REFERENCES m29.result (id, zone_id) ON UPDATE CASCADE ON DELETE CASCADE,
  UNIQUE (result_id, rule_id));
CREATE INDEX result_rule_list ON m29.result_rule (result_id, position, rule_key);
CREATE UNIQUE INDEX result_rule_finding ON m29.result_rule (finding_id) WHERE finding_id IS NOT NULL;
ALTER TABLE m29.result_rule ENABLE ROW LEVEL SECURITY;
CREATE POLICY in_scope ON m29.result_rule
  USING (zone_id = ANY ((SELECT string_to_array(current_setting('app.zones', true), ',')::uuid[])::uuid[]));
INSERT INTO m29.result (id, label, n, zone_id, rule_set_id)
SELECT uuidv7(), v.label, v.n, p.zone_id, p.rule_set_id
FROM m29.pick p CROSS JOIN (VALUES ('18000', 18000), ('2000', 2000), ('200', 200), ('new', NULL)) v(label, n) WHERE p.label = '20000';
INSERT INTO m29.result_rule (result_id, zone_id, rule_id, rule_key, rule_name, position, failed_checks, undetermined_checks, finding_id)
SELECT t.id, t.zone_id, r.id, r.rule_key, r.name, r.position,
       CASE WHEN r.read_issues = '[]' THEN '{0}'::smallint[] ELSE '{}' END, CASE WHEN r.read_issues = '[]' THEN '{}'::smallint[] ELSE '{0}' END,
       CASE WHEN r.read_issues = '[]' THEN uuidv7() END
FROM m29.result t CROSS JOIN LATERAL (SELECT r.* FROM m29.device_rule r WHERE r.rule_set_id = t.rule_set_id AND r.source_gone_at IS NULL
                                    ORDER BY r.position LIMIT t.n) r
WHERE t.n IS NOT NULL;
GRANT SELECT ON ALL TABLES IN SCHEMA m29 TO m16_module;
GRANT INSERT, UPDATE, DELETE ON m29.result_rule, m29.result TO m16_module;
VACUUM (ANALYZE) m29.device_rule;
VACUUM (ANALYZE) m29.result_rule;
ANALYZE m29.device_rule_set;
ANALYZE m29.result;
