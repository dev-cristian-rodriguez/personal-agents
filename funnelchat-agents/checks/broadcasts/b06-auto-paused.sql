-- title: Difusiones pausadas automáticamente (calidad, pago, cuenta bloqueada, plantilla)
-- db: contacts
-- severity: media
-- kind: cliente
-- key: id,reason
-- renotify_hours: 24
-- show: id,user_id,reason,paused_at
-- status 9 = PAUSED. Manual pauses are the customer's choice; the rest are brakes the customer must act on.
SELECT b.id, b.user_id,
       JSON_UNQUOTE(JSON_EXTRACT(b.smart_send_state, '$.pause_reason')) AS reason,
       JSON_UNQUOTE(JSON_EXTRACT(b.smart_send_state, '$.paused_at')) AS paused_at
FROM broadcasts b
WHERE b.status = 9
  AND COALESCE(JSON_UNQUOTE(JSON_EXTRACT(b.smart_send_state, '$.pause_reason')), 'manual') <> 'manual'
  {not_staging:b.user_id}
LIMIT 50
