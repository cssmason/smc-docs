SELECT count(*) FROM m16.core_finding c WHERE c.zone_id IN (SELECT zone_id FROM m16.zone_under WHERE under_n = 55) AND c.state = 'open' AND c.severity <> 'critical';
