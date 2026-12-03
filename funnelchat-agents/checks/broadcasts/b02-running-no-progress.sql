-- title: Difusión en curso que dejó de avanzar
-- db: contacts
-- severity: alta
-- kind: bug
-- key: id
-- renotify_hours: 6
-- show: id,user_id,contacts_count,done,last_record,idle_min
-- broadcasts.updated_at is NOT a progress signal (counter writes use raw SQL); the last delivery record is.
-- Excludes sends that never started (b01) and sends held by the pilot batch / risk gate.
SELECT b.id, b.user_id, b.contacts_count, COUNT(r.id) AS done, MAX(r.created_at) AS last_record,
       TIMESTAMPDIFF(MINUTE, COALESCE(MAX(r.created_at), b.started_at), NOW()) AS idle_min
FROM broadcasts b
LEFT JOIN broadcast_delivery_records r ON r.broadcast_id = b.id
WHERE b.status = 1 AND b.finished_at IS NULL
  AND b.started_at < NOW() - INTERVAL 20 MINUTE
  AND JSON_EXTRACT(b.smart_send_state, '$.run_started_at') IS NOT NULL
  AND JSON_EXTRACT(b.smart_send_state, '$.risk_gate_page') IS NULL
  {not_staging:b.user_id}
GROUP BY b.id, b.user_id, b.contacts_count, b.started_at
HAVING COALESCE(MAX(r.created_at), b.started_at) < NOW() - INTERVAL 20 MINUTE
ORDER BY idle_min DESC
LIMIT 50
