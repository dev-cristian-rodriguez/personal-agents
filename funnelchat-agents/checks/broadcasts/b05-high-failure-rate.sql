-- title: Difusión con tasa de error alta (en curso o recién terminada)
-- db: contacts
-- severity: alta
-- kind: cliente
-- key: broadcast_id
-- renotify_hours: 0
-- show: broadcast_id,user_id,attempted,failed,pct,top_error
-- Counts from broadcast_delivery_records (live), not broadcasts.failed_count (that one waits for webhooks).
-- Flow broadcasts (action.type 3) are excluded: they send no messages.
SELECT r.broadcast_id, b.user_id, COUNT(r.status) AS attempted, SUM(r.status IN (3, 9)) AS failed,
       ROUND(100 * SUM(r.status IN (3, 9)) / COUNT(r.status)) AS pct,
       SUBSTRING_INDEX(GROUP_CONCAT(IF(r.status IN (3, 9), COALESCE(r.meta_error_code, 'sin_codigo'), NULL)
                                    ORDER BY r.id DESC SEPARATOR ','), ',', 1) AS top_error
FROM broadcasts b
JOIN broadcast_delivery_records r ON r.broadcast_id = b.id
WHERE (b.status = 1 OR (b.status IN (2, 3, 6) AND b.finished_at > NOW() - INTERVAL 30 MINUTE))
  AND CAST(JSON_UNQUOTE(JSON_EXTRACT(b.action, '$.type')) AS UNSIGNED) <> 3
  {not_staging:b.user_id}
GROUP BY r.broadcast_id, b.user_id
HAVING attempted >= 50 AND failed / attempted >= 0.30
ORDER BY pct DESC
LIMIT 30
