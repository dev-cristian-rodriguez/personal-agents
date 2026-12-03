-- title: Automatización con ejecuciones colgadas (nunca avanzaron)
-- db: flows
-- key: flow_id
-- Same rule as checks/automations/f02, for one account and a time window: flows with a node that legitimately
-- waits (questions, waits, template buttons, forms...) are left out.
SELECT c.flow_id, COUNT(*) AS stuck, MIN(c.created_at) AS oldest
FROM contact_flow c
WHERE c.user_id IN ({uids})
  AND c.status = 1 AND c.updated_at IS NULL AND c.parked_at IS NULL
  AND c.created_at BETWEEN {since} AND {until} AND c.created_at < NOW() - INTERVAL 1 HOUR
  AND c.flow_id NOT IN (SELECT w.flow_id FROM nodes w WHERE w.type IN (3, 4, 5, 6, 13, 16, 18, 22, 24, 25, 27))
GROUP BY c.flow_id
HAVING stuck >= 3
LIMIT 20
