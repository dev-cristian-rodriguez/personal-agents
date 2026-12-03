-- title: Automatización con muchas ejecuciones colgadas desde el inicio
-- db: flows
-- severity: alta
-- kind: bug
-- key: flow_id
-- renotify_hours: 12
-- show: flow_id,user_id,stuck,oldest
-- Running rows never touched since insert: the first ExecuteNodeJob was lost or crashed. ExecuteNodeJob defines
-- fail() instead of failed() (ExecuteNodeJob.php:5819), so a crashing node never closes its run.
-- Some noise: template buttons waiting for a click also look like this, hence the per-flow threshold.
SELECT c.flow_id, c.user_id, COUNT(*) AS stuck, MIN(c.created_at) AS oldest
FROM contact_flow c
WHERE c.id > (SELECT MAX(id) FROM contact_flow) - 500000
  AND c.status = 1 AND c.updated_at IS NULL AND c.parked_at IS NULL
  AND c.created_at < NOW() - INTERVAL 1 HOUR
  {not_staging:c.user_id}
GROUP BY c.flow_id, c.user_id
HAVING stuck >= 25
ORDER BY stuck DESC
LIMIT 30
