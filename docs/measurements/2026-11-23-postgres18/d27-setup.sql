-- D27 (FEAT-0038): network segments from a CSV. 20,000 segments over the 1,000 zones of D6, of which some 3,000 hold
-- the 776,000 addresses of D6 (run d6-run.sh first); the audit trail of D2 (run d2-more.sh first) takes the records
-- of an import. One file of 5,000 rows stands for what the screen sends after it read the CSV: 2,000 rows that
-- change nothing, 1,500 to add (500 of them inside a segment that holds addresses), 800 that put a segment under
-- another zone, 300 with another note and 400 to remove.
\set ON_ERROR_STOP 1
SET client_min_messages = warning;
DROP TABLE IF EXISTS m6.zone_segment, m6.import_row, m6.segment_recalc;

CREATE TABLE m6.zone_segment (
  id uuid PRIMARY KEY DEFAULT uuidv7(),
  zone_id uuid NOT NULL REFERENCES m6.zone (id),
  address_space_id uuid NOT NULL,
  cidr cidr NOT NULL,
  note text,
  version int NOT NULL DEFAULT 1,
  created_at timestamptz NOT NULL DEFAULT now(),
  UNIQUE (address_space_id, cidr));
-- the two groups of addresses of D6 (2001:db8::2 and up, 2001:db8:1::1 and up), 256 to a segment; then segments that
-- hold no address
INSERT INTO m6.zone_segment (zone_id, address_space_id, cidr, note)
SELECT z.id, '00000000-0000-7000-8000-000000000001', set_masklen(('2001:db8::'::inet + k * 256), 120)::cidr, CASE WHEN k % 3 = 0 THEN 'floor ' || k % 9 END
FROM generate_series(0, 2343) k JOIN m6.zone z ON z.n = k % 1000;
INSERT INTO m6.zone_segment (zone_id, address_space_id, cidr, note)
SELECT z.id, '00000000-0000-7000-8000-000000000001', set_masklen(('2001:db8:1::'::inet + k * 256), 120)::cidr, NULL
FROM generate_series(0, 687) k JOIN m6.zone z ON z.n = (k * 7) % 1000;
INSERT INTO m6.zone_segment (zone_id, address_space_id, cidr, note)
SELECT z.id, '00000000-0000-7000-8000-000000000001', set_masklen(('2001:db8:ff::'::inet + k * 256), 120)::cidr, CASE WHEN k % 5 = 0 THEN 'rack ' || k % 40 END
FROM generate_series(0, 16967) k JOIN m6.zone z ON z.n = (k * 13) % 1000;
CREATE INDEX zone_segment_zone ON m6.zone_segment (zone_id, address_space_id, cidr, id);
ANALYZE m6.zone_segment;

-- what a change of a segment leaves for the background to look at (FEAT-0007)
CREATE TABLE m6.segment_recalc (id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY, segment_id uuid, cidr cidr NOT NULL, queued_at timestamptz NOT NULL DEFAULT now());

-- the rows of one request
CREATE TABLE m6.import_row (idx int PRIMARY KEY, action text NOT NULL, zone_id uuid NOT NULL, address_space_id uuid NOT NULL, cidr cidr NOT NULL, note text);
WITH s AS (SELECT s.*, z.n AS zn, row_number() OVER (ORDER BY md5(s.id::text)) AS rn,
                  s.cidr << '2001:db8:ff::/48'::cidr AS empty_one FROM m6.zone_segment s JOIN m6.zone z ON z.id = s.zone_id),
     held AS (SELECT *, row_number() OVER (ORDER BY rn) AS hn FROM s WHERE NOT empty_one),
     bare AS (SELECT *, row_number() OVER (ORDER BY rn) AS bn FROM s WHERE empty_one)
INSERT INTO m6.import_row (idx, action, zone_id, address_space_id, cidr, note)
-- 2,000 as they are
SELECT bn::int, 'set', zone_id, address_space_id, cidr, note FROM bare WHERE bn <= 2000
UNION ALL -- 1,000 new ones that hold no address
SELECT 2000 + k, 'set', (SELECT id FROM m6.zone WHERE n = k % 1000), '00000000-0000-7000-8000-000000000001', set_masklen(('2001:db8:fe::'::inet + k * 256), 120)::cidr, NULL FROM generate_series(1, 1000) k
UNION ALL -- 500 new ones inside a segment that holds addresses: sixteen addresses each, under another zone
SELECT 3000 + hn::int, 'set', (SELECT id FROM m6.zone WHERE n = (zn + 1 + hn % 900) % 1000), address_space_id, set_masklen(network(cidr)::inet + 32, 124)::cidr, 'lab' FROM held WHERE hn <= 500
UNION ALL -- 800 under another zone
SELECT 3500 + (hn - 500)::int, 'set', (SELECT id FROM m6.zone WHERE n = (zn + 1 + hn % 900) % 1000), address_space_id, cidr, note FROM held WHERE hn > 500 AND hn <= 1300
UNION ALL -- 300 with another note
SELECT 4300 + (bn - 2000)::int, 'set', zone_id, address_space_id, cidr, 'moved to rack ' || bn % 40 FROM bare WHERE bn > 2000 AND bn <= 2300
UNION ALL -- 400 to remove: 200 that hold addresses, 200 that hold none
SELECT 4600 + (hn - 1300)::int, 'remove', zone_id, address_space_id, cidr, NULL FROM held WHERE hn > 1300 AND hn <= 1500
UNION ALL
SELECT 4800 + (bn - 2300)::int, 'remove', zone_id, address_space_id, cidr, NULL FROM bare WHERE bn > 2300 AND bn <= 2500;
ANALYZE m6.import_row;
