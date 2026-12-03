-- title: Automatización con muchas ejecuciones colgadas desde el inicio
-- db: flows
-- severity: alta
-- kind: bug
-- key: flow_id
-- renotify_hours: 24
-- show: flow_id,user_id,stuck,oldest
-- Running rows never touched since insert, in flows that have NO node that legitimately waits (questions, waits,
-- template buttons, forms, call permission, request phone, agent call). Found on prod 2026-12-03: flows ending in a
-- legacy template node (type 11) never complete (sendTemplate() doesn't close the run and type 11 is not in
-- Node::isTheLastNode), so the contact stays "active" and can't re-enter the flow for 7 days. Also catches
-- ExecuteNodeJob crashes (fail() instead of failed(), ExecuteNodeJob.php:5819).
SELECT c.flow_id, c.user_id, COUNT(*) AS stuck, MIN(c.created_at) AS oldest
FROM contact_flow c
WHERE c.id > (SELECT MAX(id) FROM contact_flow) - 500000
  AND c.status = 1 AND c.updated_at IS NULL AND c.parked_at IS NULL
  AND c.created_at < NOW() - INTERVAL 1 HOUR
  AND c.flow_id NOT IN (SELECT w.flow_id FROM nodes w WHERE w.type IN (3, 4, 5, 6, 13, 16, 18, 22, 24, 25, 27))
  {not_staging:c.user_id}
GROUP BY c.flow_id, c.user_id
HAVING stuck >= 25
ORDER BY stuck DESC
LIMIT 30
