-- title: Esperas vencidas sin reanudar (¿un barrido del scheduler está caído?)
-- db: flows
-- severity: alta
-- kind: sistema
-- key: status
-- renotify_hours: 2
-- show: status,name,overdue,oldest
-- Each wait status has its own sweep (routes/console.php). Status 2 has legit exceptions (valid_hours, paused
-- contacts), hence the higher threshold for it.
SELECT c.status,
       ELT(FIELD(c.status, 2, 5, 6, 10, 12, 13, 15), 'Waiting', 'SimpleQuestion', 'AiWaiting', 'MultipleQuestion',
           'CallPermission', 'RequestPhone', 'AgentCall') AS name,
       COUNT(*) AS overdue, MIN(c.next_node_at) AS oldest
FROM contact_flow c
WHERE c.status IN (2, 5, 6, 10, 12, 13, 15)
  AND c.next_node_at < NOW() - INTERVAL 15 MINUTE
  AND c.next_node_at > NOW() - INTERVAL 2 DAY
  {not_staging:c.user_id}
GROUP BY c.status
HAVING overdue >= IF(c.status = 2, 500, 50)
