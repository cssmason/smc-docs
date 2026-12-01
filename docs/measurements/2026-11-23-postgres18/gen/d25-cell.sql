BEGIN;
SET LOCAL ROLE m16_module;
SELECT set_config('app.zones', (SELECT zones FROM m16.scope_set WHERE n = 1000), true);
WITH f AS (SELECT c.asset_id, c.fix_id, (CASE WHEN c.score_effect = 'residual' THEN LEAST(s.score, CASE c.residual_risk WHEN 'high' THEN 70 WHEN 'medium' THEN 45 ELSE 20 END) ELSE s.score END) AS sc, (CASE WHEN c.score_effect = 'residual' THEN GREATEST(CASE c.severity WHEN 'critical' THEN 1 WHEN 'high' THEN 2 WHEN 'medium' THEN 3 ELSE 4 END, CASE c.residual_risk WHEN 'high' THEN 2 WHEN 'medium' THEN 3 ELSE 4 END) ELSE CASE c.severity WHEN 'critical' THEN 1 WHEN 'high' THEN 2 WHEN 'medium' THEN 3 ELSE 4 END END) AS rk
    FROM m16.finding_brief c JOIN m16.weakness_score s ON s.weakness_id = c.subject_id
    WHERE (c.score_effect IS NULL OR c.score_effect <> 'excluded')),
  g AS (SELECT asset_id, fix_id, count(*) AS n, count(*) FILTER (WHERE rk <= 2) AS hi, max(sc * 10 + 4 - rk) AS top FROM f GROUP BY asset_id, fix_id),
  r AS (SELECT g.*, sum(n) OVER w AS n_all, sum(hi) OVER w AS hi_all, max(top) OVER w AS top_all,
               row_number() OVER (PARTITION BY asset_id ORDER BY top DESC, fix_id) AS pos,
               nth_value(top, 2) OVER (PARTITION BY asset_id ORDER BY top DESC, fix_id ROWS BETWEEN UNBOUNDED PRECEDING AND UNBOUNDED FOLLOWING) AS top_2nd
        FROM g WINDOW w AS (PARTITION BY asset_id)),
  calc AS (SELECT r.fix_id, r.asset_id, a.zone_id, r.n, a.criticality_rank,
                  round(LEAST(100, (r.top_all) / 10 + LEAST(10, 2 * ((r.hi_all) - CASE WHEN 4 - (r.top_all) % 10 <= 2 THEN 1 ELSE 0 END))) * (ARRAY[1, 0.9, 0.75, 0.6, 0.75])[a.criticality_rank] * CASE a.exposure WHEN 'internet-facing' THEN 1 ELSE 0.85 END) AS now,
                  CASE WHEN r.n_all = r.n THEN 0
                       ELSE round(LEAST(100, (CASE WHEN r.pos = 1 THEN r.top_2nd ELSE r.top_all END) / 10 + LEAST(10, 2 * ((r.hi_all - r.hi) - CASE WHEN 4 - (CASE WHEN r.pos = 1 THEN r.top_2nd ELSE r.top_all END) % 10 <= 2 THEN 1 ELSE 0 END))) * (ARRAY[1, 0.9, 0.75, 0.6, 0.75])[a.criticality_rank] * CASE a.exposure WHEN 'internet-facing' THEN 1 ELSE 0.85 END) END AS then_
           FROM r JOIN m16.asset_score a ON a.asset_id = r.asset_id WHERE r.fix_id IS NOT NULL) SELECT fix_id, sum(n) AS findings, count(*) AS assets, count(*) FILTER (WHERE criticality_rank = 1) AS critical_assets,
         sum(now - then_) AS lowered, count(*) FILTER (WHERE now > then_) AS assets_lowered FROM calc GROUP BY fix_id ORDER BY lowered DESC, fix_id LIMIT 51;
COMMIT;
