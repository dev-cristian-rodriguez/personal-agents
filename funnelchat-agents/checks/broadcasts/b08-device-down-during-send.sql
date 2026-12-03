-- title: Número desconectado en plena difusión (se están quemando los envíos)
-- db: contacts
-- severity: alta
-- kind: cliente
-- key: broadcast_id
-- renotify_hours: 3
-- show: broadcast_id,user_id,device_id,errors_15m,sample
-- The page job does not check devices.connected (ProcessContactBroadcastJob.php:747-757): a disconnected QR number
-- gets one request per contact and each one fails as SEND_ERROR, with no halt.
SELECT d.broadcast_id, MAX(b.user_id) AS user_id, MAX(d.device_id) AS device_id, COUNT(*) AS errors_15m,
       LEFT(MAX(d.error_message), 80) AS sample
FROM broadcast_deliveries d
JOIN broadcasts b ON b.id = d.broadcast_id
WHERE b.status = 1
  AND d.created_at > NOW() - INTERVAL 15 MINUTE
  AND d.error_type = 'SEND_ERROR'
  AND (d.error_message LIKE '%connect%' OR d.error_message LIKE '%not_respond%'
       OR d.error_message LIKE '%instance%' OR d.status_code = 0 OR d.status_code >= 500)
  {not_staging:b.user_id}
GROUP BY d.broadcast_id
HAVING errors_15m >= 20
LIMIT 30
