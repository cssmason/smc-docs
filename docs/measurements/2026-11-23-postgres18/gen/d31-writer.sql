BEGIN;
DO $$ DECLARE v int; BEGIN FOR i IN 1..500 LOOP v := 1 + floor(random() * 2540748)::int; UPDATE m31.tracked_finding SET disposition = CASE disposition WHEN 'none' THEN 'muted' ELSE 'none' END, updated_at = now(), version = version + 1 WHERE n = v; END LOOP; END $$;
COMMIT;
