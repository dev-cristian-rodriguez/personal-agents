-- title: Difusión con 30 % o más de envíos con error
-- db: contacts
-- key: broadcast_id
SELECT r.broadcast_id, MAX(r.user_id) AS user_id, COUNT(r.status) AS attempted, SUM(r.status IN (3, 9)) AS failed,
       ROUND(100 * SUM(r.status IN (3, 9)) / COUNT(r.status)) AS pct,
       SUBSTRING_INDEX(GROUP_CONCAT(IF(r.status IN (3, 9), COALESCE(r.meta_error_code, 'sin_codigo'), NULL)
                                    ORDER BY r.id DESC SEPARATOR ','), ',', 1) AS top_error
FROM broadcast_delivery_records r
WHERE r.broadcast_id IN (
    SELECT b.id FROM broadcasts b
    WHERE b.user_id IN ({uids}) AND b.started_at BETWEEN {since} AND {until}
      AND CAST(JSON_UNQUOTE(JSON_EXTRACT(b.action, '$.type')) AS UNSIGNED) <> 3)
GROUP BY r.broadcast_id
HAVING attempted >= 20 AND failed / attempted >= 0.30
LIMIT 20
