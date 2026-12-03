-- title: Pasos de automatización fallando (plantilla no disponible, freno de número, HTTP)
-- db: flows
-- severity: media
-- kind: cliente
-- key: flow_id,node_uuid,error_reason
-- renotify_hours: 24
-- show: flow_id,user_id,error_reason,errors_1h
SELECT l.flow_id, l.user_id, l.node_uuid, l.error_reason, COUNT(*) AS errors_1h
FROM flow_node_request_logs l
WHERE l.created_at >= NOW() - INTERVAL 1 HOUR AND l.result = 'error'
  {not_staging:l.user_id}
GROUP BY l.flow_id, l.user_id, l.node_uuid, l.error_reason
HAVING errors_1h >= 10
ORDER BY errors_1h DESC
LIMIT 30
