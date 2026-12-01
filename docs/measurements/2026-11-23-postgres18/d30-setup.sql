-- D30 (FEAT-0041): tags as a condition of mute rules and of assignment rules. Stand-ins for the tables of FEAT-0026:
-- core.tag, core.asset_tag (one row for an asset and a tag, with the zone of the asset, the standard row policy, the
-- two indexes of that draft) and the view the other modules read, core.pub_asset_tag, which writes out the scope
-- itself. The assets, findings, zones, mute rules, scopes and the role are those of D16 to D19 (run d19-run.sh
-- first); nothing of theirs is changed here.
\set ON_ERROR_STOP 1
SET client_min_messages = warning;
DROP SCHEMA IF EXISTS m30 CASCADE;
CREATE SCHEMA m30;
GRANT USAGE ON SCHEMA m30 TO m16_module;

CREATE TABLE m30.tag (
  id uuid PRIMARY KEY DEFAULT uuidv7(),
  n int NOT NULL UNIQUE,
  name text NOT NULL);
INSERT INTO m30.tag (n, name) SELECT g, 'tag-' || g FROM generate_series(1, 20) g;

-- Who carries what. Tag 1: one asset, in zone 555 (under 55, which is under 5). Tag 2: one asset in 3,000. Tag 3: one in 100. Tag 4: one in 10. Tags 5 to 20:
-- one in 33 each, so that the table is as full as the one of D15 (some 180,000 pairs for 300,000 assets).
CREATE TABLE m30.asset_tag (
  asset_id uuid NOT NULL,
  zone_id uuid NOT NULL,
  tag_id uuid NOT NULL REFERENCES m30.tag (id),
  is_manual boolean NOT NULL DEFAULT true,
  rule_ids jsonb NOT NULL DEFAULT '[]');
INSERT INTO m30.asset_tag (asset_id, zone_id, tag_id)
SELECT a.id, a.zone_id, t.id
FROM m16.asset a JOIN m30.tag t
  ON (t.n = 1 AND a.n = (SELECT min(n) FROM m16.asset WHERE zone_id = (SELECT id FROM m16.zone WHERE n = 555)))
  OR (t.n = 2 AND (hashint4(a.n) & 2147483647) % 3000 = 7)
  OR (t.n = 3 AND (hashint4(a.n) & 2147483647) % 100 = 13)
  OR (t.n = 4 AND (hashint4(a.n) & 2147483647) % 10 = 3)
  OR (t.n >= 5 AND (hashint4(a.n * 31 + t.n) & 2147483647) % 33 = 0);
ALTER TABLE m30.asset_tag ADD CONSTRAINT asset_tag_asset_tag UNIQUE (asset_id, tag_id);
CREATE INDEX asset_tag_tag ON m30.asset_tag (tag_id, zone_id, asset_id);
ALTER TABLE m30.asset_tag ENABLE ROW LEVEL SECURITY;
CREATE POLICY in_scope ON m30.asset_tag
  USING (zone_id = ANY ((SELECT string_to_array(current_setting('app.zones', true), ',')::uuid[])::uuid[]));

-- What the other modules read (DC-19): the view runs as its owner, so it writes the scope out itself; with no scope
-- set it gives no row.
CREATE VIEW m30.pub_asset_tag AS
  SELECT asset_id, zone_id, tag_id FROM m30.asset_tag
  WHERE zone_id = ANY ((SELECT string_to_array(nullif(current_setting('app.zones', true), ''), ',')::uuid[])::uuid[]);
GRANT SELECT ON m30.pub_asset_tag, m30.tag TO m16_module;

-- The tags a mute rule names (in the draft a jsonb column of exception.mute_rule; a table here so that the rules of
-- D19 stay as they are). A rule with no row here has no condition on tags.
CREATE TABLE m30.rule_tag (
  mute_rule_id uuid NOT NULL,
  tag_id uuid NOT NULL,
  PRIMARY KEY (mute_rule_id, tag_id));
CREATE INDEX rule_tag_tag ON m30.rule_tag (tag_id);
GRANT SELECT ON m30.rule_tag TO m16_module;

-- Assets under zone 5 (itself and the 110 under it) that do not carry tag 4: the ones that get it in part 3, one, a
-- hundred and ten thousand of them; the ten thousand also in a hundred batches, the way events are handed over.
CREATE TABLE m30.pick_asset (
  label text NOT NULL,
  asset_id uuid NOT NULL,
  zone_id uuid NOT NULL,
  batch int NOT NULL,
  PRIMARY KEY (label, asset_id));
WITH free AS (
  SELECT a.id, a.zone_id, row_number() OVER (ORDER BY hashint4(a.n)) AS rn
  FROM m16.asset a
  WHERE a.zone_id IN (SELECT zone_id FROM m16.zone_under WHERE under_n = 5)
    AND NOT EXISTS (SELECT 1 FROM m30.asset_tag t WHERE t.asset_id = a.id AND t.tag_id = (SELECT id FROM m30.tag WHERE n = 4)))
INSERT INTO m30.pick_asset (label, asset_id, zone_id, batch)
SELECT l.label, f.id, f.zone_id, (f.rn - 1) / 100 FROM free f JOIN (VALUES ('1', 1), ('100', 100), ('10000', 10000)) l(label, n) ON f.rn <= l.n;
CREATE INDEX pick_asset_batch ON m30.pick_asset (label, batch);
GRANT SELECT ON m30.pick_asset TO m16_module;

ANALYZE m30.tag; ANALYZE m30.asset_tag; ANALYZE m30.rule_tag; ANALYZE m30.pick_asset;
