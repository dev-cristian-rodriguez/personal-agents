-- title: Número de WhatsApp desconectado
-- db: users
-- key: device_id
-- state: true
-- Current state, not a time window: a connected number now means nothing to compare with "before".
SELECT d.id AS device_id, d.user_id, d.provider, d.status
FROM devices d
WHERE d.user_id IN ({uids}) AND d.retired_at IS NULL AND d.connected = 0
LIMIT 20
