-- title: Difusión marcada "en curso" que nunca arrancó
-- db: contacts
-- severity: alta
-- kind: bug
-- key: id
-- renotify_hours: 6
-- show: id,user_id,device_id,started_at,minutes
-- Status flips to RUNNING before ProcessBroadcastJob is dispatched (CheckAndRunPendingBroadcasts, save, execute,
-- template approval); if the dispatch is lost, or the action is missing (ProcessBroadcastJob.php:210-221 returns
-- without markFailed), run_started_at is never written and nothing will ever finish it.
SELECT b.id, b.user_id, b.device_id, b.started_at, TIMESTAMPDIFF(MINUTE, b.started_at, NOW()) AS minutes
FROM broadcasts b
WHERE b.status = 1 AND b.finished_at IS NULL
  AND b.started_at < NOW() - INTERVAL 10 MINUTE
  AND b.started_at > NOW() - INTERVAL 7 DAY
  AND JSON_EXTRACT(b.smart_send_state, '$.run_started_at') IS NULL
  AND COALESCE(JSON_EXTRACT(b.info, '$.publish_as_status') = TRUE, FALSE) = FALSE
  {not_staging:b.user_id}
ORDER BY b.started_at
LIMIT 50
