-- title: Difusiones que fallaron o que el sistema detuvo
-- db: contacts
-- severity: media
-- kind: cliente
-- key: id
-- renotify_hours: 0
-- show: id,user_id,result,reason,contacts_count,sent_count
-- Calibrated on prod (7 days to 2026-12-03): PARTIALLY_FAILED (6) is the normal outcome (~60/day, ~18 % unreachable
-- contacts), so it is NOT alerted here (b05 covers high error rates). Alerted: FAILED (3), usually template
-- rejected/expired, and sends the system stopped after a long pause (stop_reason pause_expired, ~80 % unsent).
SELECT b.id, b.user_id,
       IF(b.status = 3, 'fallida', 'detenida por pausa vencida') AS result,
       COALESCE(JSON_UNQUOTE(JSON_EXTRACT(b.info, '$.reason')), '-') AS reason,
       b.contacts_count, b.sent_count
FROM broadcasts b
WHERE b.finished_at > NOW() - INTERVAL 30 MINUTE
  AND (b.status = 3
       OR (b.status = 6 AND JSON_UNQUOTE(JSON_EXTRACT(b.smart_send_state, '$.stop_reason')) = 'pause_expired'))
  {not_staging:b.user_id}
ORDER BY b.finished_at DESC
LIMIT 50
