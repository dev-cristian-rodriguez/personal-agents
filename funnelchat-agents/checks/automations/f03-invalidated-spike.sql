-- title: Pico de ejecuciones invalidadas en una automatización
-- db: flows
-- severity: media
-- kind: bug
-- key: flow_id
-- renotify_hours: 6
-- show: flow_id,user_id,invalidated_15m
-- status 7 = Invalidated: node deleted mid-run, loop guard, missing sub-flow, lost cache... The DB has no reason
-- column; the reason is in CloudWatch (flow.loop_guard.tripped, flow.pending.stranded.invalidated, ...).
SELECT c.flow_id, c.user_id, COUNT(*) AS invalidated_15m
FROM contact_flow c
WHERE c.id > (SELECT MAX(id) FROM contact_flow) - 500000
  AND c.status = 7 AND c.updated_at >= NOW() - INTERVAL 15 MINUTE
  {not_staging:c.user_id}
GROUP BY c.flow_id, c.user_id
HAVING invalidated_15m >= 20
ORDER BY invalidated_15m DESC
LIMIT 30
