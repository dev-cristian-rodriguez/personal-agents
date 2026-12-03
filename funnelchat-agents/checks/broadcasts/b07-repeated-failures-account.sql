-- title: Cuenta con varias difusiones fallidas en 24 h
-- db: contacts
-- severity: media
-- kind: cliente
-- key: user_id
-- renotify_hours: 24
-- show: user_id,failed,broadcasts,reasons
SELECT b.user_id, COUNT(*) AS failed, GROUP_CONCAT(b.id ORDER BY b.id DESC) AS broadcasts,
       GROUP_CONCAT(DISTINCT COALESCE(JSON_UNQUOTE(JSON_EXTRACT(b.info, '$.reason')), '-')) AS reasons
FROM broadcasts b
WHERE b.status IN (3, 6) AND b.finished_at > NOW() - INTERVAL 24 HOUR
  AND COALESCE(JSON_UNQUOTE(JSON_EXTRACT(b.smart_send_state, '$.stop_reason')), '') <> 'user'
  {not_staging:b.user_id}
GROUP BY b.user_id
HAVING failed >= 3
ORDER BY failed DESC
LIMIT 30
