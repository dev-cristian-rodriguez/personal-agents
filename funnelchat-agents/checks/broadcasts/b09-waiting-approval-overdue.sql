-- title: Difusión atascada esperando aprobación de plantilla
-- db: contacts
-- severity: baja
-- kind: bug
-- key: id
-- renotify_hours: 24
-- show: id,user_id,send_at,created_at
-- status 7 = WAITING_TEMPLATE_APPROVAL. broadcast:expire-waiting-approval should have closed these.
SELECT b.id, b.user_id, b.send_at, b.created_at
FROM broadcasts b
WHERE b.status = 7
  AND ((b.send_at IS NOT NULL AND b.send_at < NOW() - INTERVAL 30 MINUTE)
       OR (b.send_at IS NULL AND b.created_at < NOW() - INTERVAL 7 DAY))
  {not_staging:b.user_id}
LIMIT 50
