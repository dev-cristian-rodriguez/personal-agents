-- title: Cuenta con varias difusiones fallidas en 24 h
-- db: contacts
-- severity: media
-- kind: cliente
-- key: user_id
-- renotify_hours: 24
-- show: user_id,failed,broadcasts,reasons
-- Same definition of "failed" as b04 (PARTIALLY_FAILED alone is normal and not counted).
SELECT b.user_id, COUNT(*) AS failed, GROUP_CONCAT(b.id ORDER BY b.id DESC) AS broadcasts,
       GROUP_CONCAT(DISTINCT COALESCE(JSON_UNQUOTE(JSON_EXTRACT(b.info, '$.reason')),
                                      JSON_UNQUOTE(JSON_EXTRACT(b.smart_send_state, '$.stop_reason')), '-')) AS reasons
FROM broadcasts b
WHERE b.finished_at > NOW() - INTERVAL 24 HOUR
  AND (b.status = 3
       OR (b.status = 6 AND JSON_UNQUOTE(JSON_EXTRACT(b.smart_send_state, '$.stop_reason')) = 'pause_expired'))
  {not_staging:b.user_id}
GROUP BY b.user_id
HAVING failed >= 2
ORDER BY failed DESC
LIMIT 30
