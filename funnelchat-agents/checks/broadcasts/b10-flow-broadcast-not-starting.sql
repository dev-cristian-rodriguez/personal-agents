-- title: Difusión de tipo Flujo que no logra iniciar la automatización
-- db: contacts
-- severity: media
-- kind: cliente
-- key: broadcast_id
-- renotify_hours: 0
-- show: broadcast_id,user_id,flow_id,unavailable,not_started,started
-- Content type Flujo (action.type 3): FLOW_UNAVAILABLE = automation missing/disabled; skip flow_not_started =
-- refused by the automation's own rules.
SELECT d.broadcast_id, b.user_id, JSON_UNQUOTE(JSON_EXTRACT(b.info, '$.flow_id')) AS flow_id,
       SUM(d.error_type = 'FLOW_UNAVAILABLE') AS unavailable,
       SUM(d.skip_reason = 'flow_not_started') AS not_started,
       SUM(d.uid LIKE 'flow\_start\_%') AS started
FROM broadcasts b
JOIN broadcast_deliveries d ON d.broadcast_id = b.id
WHERE CAST(JSON_UNQUOTE(JSON_EXTRACT(b.action, '$.type')) AS UNSIGNED) = 3
  AND (b.status = 1 OR b.finished_at > NOW() - INTERVAL 30 MINUTE)
  {not_staging:b.user_id}
GROUP BY d.broadcast_id, b.user_id, flow_id
HAVING unavailable + not_started >= 10 AND unavailable + not_started > started
LIMIT 30
