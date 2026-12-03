# FunnelChat agents (production monitoring)

Hermes agents that watch FunnelChat **in production** from a **read-only** copy of its MySQL DBs. They find broadcasts
(difusiones) and automations (flujos) that fail, get stuck or loop, tell the team, and later prepare the fix and tell
the affected customer.

They replace `../jerry-assistants-archived/` (PR reviewers for Jerry: archived test assistants, not used anymore).

## Layers

```
              VPS (user cristian)                                        FunnelChat AWS
 ┌──────────────────────────────────────────────────────────┐
 │ fc-tunnel.service ── ssh ──────────────────────────────────────► bastion ──► Aurora (contacts, flows, users)
 │      ▲ 127.0.0.1:3307/3308/3309 only                      │                 MySQL users are READ-ONLY
 │ fc-sql   one read statement, READ ONLY session, 20 s limit│
 │ fc-watch runs checks/<area>/*.sql, prints only NEW findings│
 │ Hermes cron fc-watch-broadcasts / fc-watch-automations    │──► Telegram / team channel
 │      (every 10 min, no AI, nothing printed = silent)       │
 │ findings.jsonl ──► phase 2: AI triage (company pool)       │──► GitHub issue / draft PR assigned to the dev
 │                                                            │──► Nova message to the customer (human-approved)
 └──────────────────────────────────────────────────────────┘
```

**Phase 1 (this folder today): detect and tell the team.** Pure SQL, no AI, no writing anywhere.
**Phase 2 (next): diagnose and act.** For `kind: bug` findings an AI job (company Claude pool) reads the code and opens
an issue / draft PR assigned to the dev. For `kind: cliente` findings it drafts a Nova message for the customer. Both
are behind switches in `config.env` and need the team's OK.

## The checks

Each `checks/<area>/*.sql` is one rule. Its header says its title, DB, severity, kind (`bug` / `cliente` / `sistema`),
dedup key and how often to repeat it (see `bin/fc-watch`). To add a rule, add a file; `git pull` on the VPS is enough.

| Area | Rule | Kind |
| --- | --- | --- |
| broadcasts | b01 RUNNING but never dispatched (`run_started_at` NULL) | bug |
| | b02 RUNNING with no new delivery record for 20 min | bug |
| | b03 PENDING 10+ min past `send_at` (scheduler down) | sistema |
| | b04 finished FAILED / PARTIALLY_FAILED (not stopped by the user) | cliente |
| | b05 ≥30 % failed recipients (live, from `broadcast_delivery_records`) | cliente |
| | b06 auto-paused: quality, payment, account locked, template, rejection rate | cliente |
| | b07 account with 3+ failed broadcasts in 24 h | cliente |
| | b08 QR number disconnected mid-send (SEND_ERROR burst) | cliente |
| | b09 stuck waiting for template approval | bug |
| | b10 "Flujo" broadcast that can't start the automation | cliente |
| automations | f01 overdue waits per status (a sweep is down) | sistema |
| | f02 runs stuck since insert, per flow | bug |
| | f03 spike of Invalidated runs, per flow | bug |
| | f04 contact looping through automations (sub-flow ping-pong) | cliente |
| | f05 node errors: template unavailable, number brake, HTTP | cliente |
| | f06 failed queue jobs of the flow/broadcast engine | bug |
| | f07 no automation started in 30 min | sistema |

Thresholds were calibrated against production on 2026-12-03 (read-only); recheck them with `fc-watch <dir> --dry-run --all` against production before resuming
the jobs. Staging shares the production DB: fill `STAGING_USERS` in `config.env` or its rows look stuck.

## Install (VPS, as cristian)

1. `sudo apt install -y mysql-client`
2. Put the bastion's private key in `~/.hermes/secrets/bastion.pem` (`chmod 600`).
3. `cd ~/personal-agents && git pull && funnelchat-agents/install.sh` creates `~/.hermes/secrets/funnelchat-db.env`
   (chmod 600). Fill it in (same variables as `apps/conversations/.claude/db/config.env`), then run `install.sh` again.
4. Test: `fc-sql --db contacts --table "SELECT status, COUNT(*) FROM broadcasts GROUP BY status"`
5. `fc-watch ~/personal-agents/funnelchat-agents/checks/broadcasts --dry-run --all`
6. `hermes cron run fc-watch-broadcasts`, then `hermes cron resume fc-watch-broadcasts` (same for automations).

## Safety

- The MySQL users must be read-only (`SHOW GRANTS` must show only SELECT). `fc-sql` is the second lock: one read
  statement, `SET SESSION TRANSACTION READ ONLY`, `max_execution_time`.
- The tunnel listens on 127.0.0.1 of the VPS only. Credentials live in `~/.hermes/secrets/` (chmod 600), never here.
- Alerts carry ids (broadcast, flow, user), never customer names, phones or message text.
- Heavy tables (`messages`, `broadcast_deliveries`, `contact_flow`) are always bounded by status, `broadcast_id`, a
  recent id range or an indexed date. A full scan once took the DB down
  (`apps/conversations/docs/incidents/2026-06-23_tag-contacts-fullscan-pileup.md`).
