-- title: Difusión pausada sola (calidad, pago, cuenta bloqueada, plantilla)
-- db: contacts
-- key: id
SELECT b.id, b.user_id, JSON_UNQUOTE(JSON_EXTRACT(b.smart_send_state, '$.pause_reason')) AS reason,
       JSON_UNQUOTE(JSON_EXTRACT(b.smart_send_state, '$.paused_at')) AS paused_at
FROM broadcasts b
WHERE b.user_id IN ({uids}) AND b.status = 9
  AND COALESCE(JSON_UNQUOTE(JSON_EXTRACT(b.smart_send_state, '$.pause_reason')), 'manual') <> 'manual'
  AND b.updated_at BETWEEN {since} AND {until}
LIMIT 20
