-- title: Contacto atrapado en un bucle de automatizaciones
-- db: flows
-- severity: alta
-- kind: cliente
-- key: user_id,contact_id
-- renotify_hours: 6
-- show: user_id,contact_id,runs_10m,flows,subflow_hops
-- Sub-flow ping-pong (A -> B -> A) bypasses the start guards and the per-run loop guard; each hop is a new row.
SELECT c.user_id, c.contact_id, COUNT(*) AS runs_10m, COUNT(DISTINCT c.flow_id) AS flows,
       SUM(c.cause_type = 4) AS subflow_hops
FROM contact_flow c
WHERE c.id > (SELECT MAX(id) FROM contact_flow) - 300000
  AND c.created_at >= NOW() - INTERVAL 10 MINUTE
  {not_staging:c.user_id}
GROUP BY c.user_id, c.contact_id
HAVING runs_10m > 15
ORDER BY runs_10m DESC
LIMIT 30
