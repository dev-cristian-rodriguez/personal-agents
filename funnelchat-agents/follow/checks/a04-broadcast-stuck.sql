-- title: Difusión trabada (en curso sin avanzar 20 min, o programada y sin arrancar)
-- db: contacts
-- key: id
-- state: true
SELECT b.id, b.user_id, b.status, b.contacts_count, b.sent_count, b.send_at, b.started_at
FROM broadcasts b
WHERE b.user_id IN ({uids})
  AND ((b.status = 1 AND b.finished_at IS NULL AND b.updated_at < NOW() - INTERVAL 20 MINUTE
        AND b.started_at > NOW() - INTERVAL 7 DAY)
       OR (b.status = 0 AND b.send_at < NOW() - INTERVAL 15 MINUTE AND b.send_at > NOW() - INTERVAL 7 DAY))
LIMIT 20
