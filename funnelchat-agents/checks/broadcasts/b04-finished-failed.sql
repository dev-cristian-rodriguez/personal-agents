-- title: Difusiones que terminaron fallidas
-- db: contacts
-- severity: media
-- kind: cliente
-- key: id
-- renotify_hours: 0
-- show: id,user_id,status,reason,contacts_count,failed_count
-- status 3 = FAILED, 6 = PARTIALLY_FAILED. Stops made by the user (stop_reason=user) are not failures.
SELECT b.id, b.user_id, IF(b.status = 3, 'fallida', 'parcial') AS status,
       COALESCE(JSON_UNQUOTE(JSON_EXTRACT(b.info, '$.reason')), '-') AS reason,
       b.contacts_count, b.failed_count
FROM broadcasts b
WHERE b.status IN (3, 6) AND b.finished_at > NOW() - INTERVAL 30 MINUTE
  AND COALESCE(JSON_UNQUOTE(JSON_EXTRACT(b.smart_send_state, '$.stop_reason')), '') <> 'user'
  {not_staging:b.user_id}
ORDER BY b.finished_at DESC
LIMIT 50
