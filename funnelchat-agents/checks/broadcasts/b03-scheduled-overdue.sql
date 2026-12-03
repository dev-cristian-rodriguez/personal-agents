-- title: Difusiones programadas que no salieron a su hora (¿scheduler caído?)
-- db: contacts
-- severity: alta
-- kind: sistema
-- key: id
-- renotify_hours: 2
-- show: id,user_id,send_at,late_min
-- broadcast:execute runs every minute; a PENDING row 10+ minutes past send_at means it is not running.
SELECT b.id, b.user_id, b.send_at, TIMESTAMPDIFF(MINUTE, b.send_at, NOW()) AS late_min
FROM broadcasts b
WHERE b.status = 0 AND b.send_at < NOW() - INTERVAL 10 MINUTE
  AND b.send_at > NOW() - INTERVAL 3 DAY
  {not_staging:b.user_id}
ORDER BY b.send_at
LIMIT 50
