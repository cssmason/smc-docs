BEGIN;
SET LOCAL ROLE m16_module;
SELECT set_config('app.zones', (SELECT zones FROM m16.scope_set WHERE n = 1000), true) IS NOT NULL;
SELECT asset_id, tag_id FROM m30.pub_asset_tag WHERE asset_id = ANY ('{01a22a61-6710-736a-a03a-ffed1b0640b0}'::uuid[]);
COMMIT;
