BEGIN;
SET LOCAL ROLE m16_module;
SELECT set_config('app.zones', (SELECT zones FROM m16.scope_set WHERE n = 1000), true);
SELECT count(*), count(fix_id), sum(sc) FROM (SELECT c.asset_id, c.fix_id, (CASE WHEN c.score_effect = 'residual' THEN LEAST(s.score, CASE c.residual_risk WHEN 'high' THEN 70 WHEN 'medium' THEN 45 ELSE 20 END) ELSE s.score END) AS sc, (CASE WHEN c.score_effect = 'residual' THEN GREATEST(CASE c.severity WHEN 'critical' THEN 1 WHEN 'high' THEN 2 WHEN 'medium' THEN 3 ELSE 4 END, CASE c.residual_risk WHEN 'high' THEN 2 WHEN 'medium' THEN 3 ELSE 4 END) ELSE CASE c.severity WHEN 'critical' THEN 1 WHEN 'high' THEN 2 WHEN 'medium' THEN 3 ELSE 4 END END) AS rk
    FROM m16.finding_brief c JOIN m16.weakness_score s ON s.weakness_id = c.subject_id
    WHERE (c.score_effect IS NULL OR c.score_effect <> 'excluded')) f;
COMMIT;
