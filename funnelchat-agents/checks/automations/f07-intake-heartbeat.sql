-- title: No ha iniciado ninguna automatización en 30 minutos (¿entrada caída?)
-- db: flows
-- severity: alta
-- kind: sistema
-- key: check
-- renotify_hours: 1
-- show: last_run,minutes
SELECT 'heartbeat' AS `check`, MAX(c.created_at) AS last_run,
       TIMESTAMPDIFF(MINUTE, MAX(c.created_at), NOW()) AS minutes
FROM contact_flow c
WHERE c.id > (SELECT MAX(id) FROM contact_flow) - 50000
HAVING MAX(c.created_at) < NOW() - INTERVAL 30 MINUTE
