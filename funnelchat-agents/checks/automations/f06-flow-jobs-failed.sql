-- title: Jobs del motor de automatizaciones fallando en la cola
-- db: contacts
-- severity: alta
-- kind: bug
-- key: job
-- renotify_hours: 6
-- show: job,failed_15m,last,sample
-- failed_jobs lives on the default connection and is pruned after 72 h.
SELECT CASE WHEN f.payload LIKE '%ExecuteNodeJob%' THEN 'ExecuteNodeJob'
            WHEN f.payload LIKE '%MessageReceivedJob%' THEN 'MessageReceivedJob'
            WHEN f.payload LIKE '%TagAddedJob%' THEN 'TagAddedJob'
            ELSE 'ProcessContactBroadcastJob' END AS job,
       COUNT(*) AS failed_15m, MAX(f.failed_at) AS last,
       LEFT(SUBSTRING_INDEX(MAX(f.exception), CHAR(10), 1), 120) AS sample
FROM failed_jobs f
WHERE f.failed_at >= NOW() - INTERVAL 15 MINUTE
  AND (f.payload LIKE '%ExecuteNodeJob%' OR f.payload LIKE '%MessageReceivedJob%'
       OR f.payload LIKE '%TagAddedJob%' OR f.payload LIKE '%ProcessContactBroadcastJob%')
GROUP BY job
HAVING failed_15m >= 5
