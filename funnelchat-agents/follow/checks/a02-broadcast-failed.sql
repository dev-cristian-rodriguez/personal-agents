-- title: Difusión fallida o detenida por pausa vencida
-- db: contacts
-- key: id
SELECT b.id, b.user_id, IF(b.status = 3, 'fallida', 'pausa vencida') AS result,
       COALESCE(JSON_UNQUOTE(JSON_EXTRACT(b.info, '$.reason')), '-') AS reason, b.contacts_count, b.sent_count
FROM broadcasts b
WHERE b.user_id IN ({uids})
  AND b.finished_at BETWEEN {since} AND {until}
  AND (b.status = 3
       OR (b.status = 6 AND JSON_UNQUOTE(JSON_EXTRACT(b.smart_send_state, '$.stop_reason')) = 'pause_expired'))
LIMIT 20
