-- title: Pasos de automatización con error
-- db: flows
-- key: flow_id,error_reason
SELECT l.flow_id, l.error_reason, COUNT(*) AS errors
FROM flow_node_request_logs l
WHERE l.user_id IN ({uids}) AND l.result = 'error' AND l.created_at BETWEEN {since} AND {until}
GROUP BY l.flow_id, l.error_reason
HAVING errors >= 3
LIMIT 20
