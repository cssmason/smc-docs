-- D26 (FEAT-0037): a zone moved under another parent, on the tree, the exceptions and the mute rules of D19
-- (1,000 zones in three levels, 2,540,000 open findings, some 600 exceptions in effect on a weakness in a zone and
-- the zones under it, 1,000 mute rules); run d19-run.sh first. D20 to D25 leave these tables as they were.
-- Adds the parent of each zone as core keeps it (D19 kept only "a zone and each zone it lies under", which a module
-- works out from the parents) and who was given which zones, so that "who loses sight of the zone" can be counted.
-- Nothing else is kept: every move of d26-run.sh is made and looked at inside a transaction that is rolled back.
\set ON_ERROR_STOP 1
SET client_min_messages = warning;
SET ROLE m16_owner;
DROP TABLE IF EXISTS m16.zone_parent, m16.scope_grant;

-- The tree of D19: 0 to 9 are the tops, the parent of zone n is n / 10.
CREATE TABLE m16.zone_parent AS
  SELECT z.id, z.n, p.id AS parent_id FROM m16.zone z LEFT JOIN m16.zone p ON z.n >= 10 AND p.n = z.n / 10;
ALTER TABLE m16.zone_parent ADD PRIMARY KEY (id);
CREATE UNIQUE INDEX zone_parent_n ON m16.zone_parent (n);
CREATE INDEX zone_parent_parent ON m16.zone_parent (parent_id);

-- Some 2,000 grants to 600 subjects: most on a zone of the lowest level, one in five on a zone of the middle level,
-- one in twenty on a top.
CREATE TABLE m16.scope_grant AS
  SELECT DISTINCT 'u' || ((g * 31) % 600) AS subject_ref, z.id AS zone_id
  FROM generate_series(1, 2000) g
  JOIN m16.zone z ON z.n = CASE WHEN g % 20 = 0 THEN (g / 20) % 10 WHEN g % 5 = 0 THEN 10 + (g * 7) % 90 ELSE 100 + (g * 13) % 900 END;
ALTER TABLE m16.scope_grant ADD PRIMARY KEY (subject_ref, zone_id);
CREATE INDEX scope_grant_zone ON m16.scope_grant (zone_id);

-- core.asset has an index by zone (FEAT-0007); the table of D16 was never asked for the assets of a zone before
CREATE INDEX IF NOT EXISTS asset_zone ON m16.asset (zone_id);

GRANT SELECT ON m16.zone_parent, m16.scope_grant TO m16_module;
ANALYZE m16.zone_parent; ANALYZE m16.scope_grant;
