# FunnelChat agents (production monitoring)

Hermes agents that watch FunnelChat **in production** from a **read-only** copy of its MySQL DBs. They find broadcasts
(difusiones) and automations (flujos) that fail, get stuck or loop, tell the team, and later prepare the fix and tell
the affected customer.

They replace `../jerry-assistants-archived/` (PR reviewers for Jerry: archived test assistants, not used anymore).

## The agents

| Agent | Command | Uses AI? | What it does | Output |
| --- | --- | --- | --- | --- |
| **Vigía** (watcher) | `fc-watch checks/<area>` | No (plain SQL) | Every 10 min runs the rules below and reports only what is NEW | Team channel |
| **Diagnosticador** | `fc-agents triage` | Yes, company pool | For `bug` / `sistema` findings: one diagnosis per rule. Reads the monorepo (read-only clone) and production (read-only) and finds the cause (`file:line`), the impact and the fix + test | Team channel; with `GITHUB_WRITE=true` also a GitHub issue assigned to `ASSIGNEE` with the draft patch |
| **Mensajero** | `fc-agents notify` | Yes, company pool | For `cliente` findings: one draft per account owner, in plain words, with what to do | Team channel. **Nothing reaches the customer** until someone runs `fc-agents approve <id>` with `NOTIFY_CUSTOMERS=true` |
| **Vigilante de cuentas** | `fc-follow watch` / `fc-follow review` | Review only (company pool, once a day per account) | After a customer's reported error is fixed, watches THAT account for `FOLLOW_DAYS` (2) days: `follow/checks/*.sql` every 10 min (number disconnected, broadcasts failed/stuck/auto-paused/high error, automations stuck or erroring), and a daily AI review that compares the account before/after the fix, also through the account's own API (admin impersonation, GET only) | Team channel; on the issue (`GITHUB_WRITE=true`): "👀 vigilando", "⚠️ el arreglo no funcionó" (AI verdict only) and the final "✅ verificado" / "⚠️ no quedó resuelto" |

```
              VPS (user cristian)                                        FunnelChat AWS
 ┌───────────────────────────────────────────────────────────┐
 │ fc-tunnel.service ── ssh ───────────────────────────────────────► bastion ──► Aurora (contacts, flows, users)
 │      ▲ 127.0.0.1 only                                      │                 MySQL users are READ-ONLY
 │ fc-sql     one read statement, READ ONLY session, 20 s     │
 │ fc-watch   checks/<area>/*.sql  ──► findings.jsonl         │──► team channel (Telegram)
 │ fc-agents triage  (every 30 min) ─┐                        │──► team channel + GitHub issue (optional)
 │ fc-agents notify  (every 30 min) ─┤ fc-pool-task           │──► team channel: draft + approve command
 │ fc-agents approve <id>  (a person)│  └► claude-tarea        │──► Nova: POST /api/admin/mensajes (novedad)
 └───────────────────────────────────┴───────────────────────┘
```

**AI runs (fc-pool-task)** use the company Claude pool (`claude-tarea --no-esperar`; no quota = skipped, retried next
run). Their only tools: `Read/Grep/Glob` in the monorepo clone (secrets and home config denied) and `fc-sql`, which in
these runs also refuses customer-data columns (names, phones, emails, message text, payloads). Instructions:
`skills/diagnosticador.md`, `skills/mensajero.md`.

**Not a PR yet, on purpose:** the writer token can only write issues (no push, merge or deploy). The issue carries the
draft patch; a dev (or Jerry) turns it into a PR. Real example: rule f02 found the template-ending flows bug (~18k
stuck runs), fixed in the monorepo branch `fix/flow-terminal-template-node`.

## The checks

Each `checks/<area>/*.sql` is one rule. Its header says its title, DB, severity, kind (`bug` / `cliente` / `sistema`),
dedup key and how often to repeat it (see `bin/fc-watch`). To add a rule, add a file; `git pull` on the VPS is enough.

| Area | Rule | Kind |
| --- | --- | --- |
| broadcasts | b01 RUNNING but never dispatched (`run_started_at` NULL) | bug |
| | b02 RUNNING with no new delivery record for 20 min | bug |
| | b03 PENDING 10+ min past `send_at` (scheduler down) | sistema |
| | b04 FAILED, or stopped by the system after a long pause (PARTIALLY_FAILED alone is normal: ~60/day) | cliente |
| | b05 ≥30 % failed recipients (live, from `broadcast_delivery_records`) | cliente |
| | b06 auto-paused: quality, payment, account locked, template, rejection rate | cliente |
| | b07 account with 2+ failed broadcasts in 24 h (same definition as b04) | cliente |
| | b08 QR number disconnected mid-send (SEND_ERROR burst) | cliente |
| | b09 stuck waiting for template approval | bug |
| | b10 "Flujo" broadcast that can't start the automation | cliente |
| automations | f01 overdue waits per status (a sweep is down) | sistema |
| | f02 runs stuck since insert, per flow (flows with legit waiting nodes excluded) | bug |
| | f03 spike of Invalidated runs, per flow | bug |
| | f04 contact looping through automations (sub-flow ping-pong) | cliente |
| | f05 node errors: template unavailable, number brake, HTTP | cliente |
| | f06 failed queue jobs of the flow/broadcast engine | bug |
| | f07 no automation started in 30 min | sistema |

Thresholds were calibrated against production on 2026-12-03 (read-only); recheck them with
`fc-watch <dir> --dry-run --all` before resuming the jobs. Staging shares the production DB: fill `STAGING_USERS` in `config.env` or its rows look stuck.

## Vigilante de cuentas (account follow-up after a fix)

Jerry closes reports from the WhatsApp group with an issue and a "✅ ya está en producción", but nobody checks the
account that reported it. Jerry strips emails and phones from the issue, so the account is given by a person:

- On the issue (team members only): a comment `/vigilar 4929` (user_id; `/vigilar 4929 5d` for 5 days). Never an email
  on GitHub.
- On the VPS: `fc-follow add <user_id|email> --issue 2050` (`--dias N`), `fc-follow list`, `fc-follow remove <user_id>`.

The follow covers the account owner and its agent sub-users. It starts when the issue is closed (or when it was asked
for, if later), ignores problems the account already had at the start (a number disconnected for months), and ends
after `FOLLOW_DAYS` with a comment on the issue. Impersonation (`IMPERSONATE=true`): one `POST /impersonate/{owner}`
with the admin token in `~/.hermes/secrets/fc-admin-token` (install.sh asks for it; replace it with `fc-follow set-token`) per review (2-3 per account), then only the GET paths in
`IMPERSONATE_GETS`; emails, phones and tokens are removed before anything reaches the AI. The impersonation is audited
by accounts (`impersonation_tokens`, `audit_events`) and the 3 h token is never stored.

## Install (VPS, as cristian)

1. `sudo apt install -y mysql-client`
2. Put the bastion's private key in `~/.hermes/secrets/bastion.pem` (`chmod 600`).
3. `cd ~/personal-agents && git pull && funnelchat-agents/install.sh` creates `~/.hermes/secrets/funnelchat-db.env`
   (chmod 600). Fill it in (same variables as `apps/conversations/.claude/db/config.env`), then run `install.sh` again.
4. Test: `fc-sql --db contacts --table "SELECT status, COUNT(*) FROM broadcasts GROUP BY status"`
5. `fc-watch ~/personal-agents/funnelchat-agents/checks/broadcasts --dry-run --all`
6. `hermes cron run fc-watch-broadcasts`, then `hermes cron resume fc-watch-broadcasts` (same for automations).
7. Agents (need `claude-tarea` and Claude Code on the VPS, already there): `fc-agents triage --dry-run` and
   `fc-agents notify --dry-run`; then `hermes cron resume fc-agents-triage` / `fc-agents-notify`.
8. Optional, after the team's OK:
   - GitHub issues: `GITHUB_WRITE=true` and `ASSIGNEE=<github login>` in `config.env` (on, assigned to `cristian-funnelchat`). One open issue per rule: while it is open the agent does not open another one.
   - Customer messages: a dedicated Nova admin access key (its SHA-256 added to Nova's `ADMIN_ACCESS_KEYS`, a code
     change in `apps/nova`) in `~/.hermes/secrets/nova-admin-key`, `NOVA_API_URL`, and `NOTIFY_CUSTOMERS=true`.
     Then `fc-agents pending` → `fc-agents approve <id>` (or `discard`).

## Safety

- The MySQL users must be read-only (`SHOW GRANTS` must show only SELECT). `fc-sql` is the second lock: one read
  statement, `SET SESSION TRANSACTION READ ONLY`, `max_execution_time`.
- The tunnel listens on 127.0.0.1 of the VPS only. Credentials live in `~/.hermes/secrets/` (chmod 600), never here.
- Alerts carry ids (broadcast, flow, user), never customer names, phones or message text.
- Heavy tables (`messages`, `broadcast_deliveries`, `contact_flow`) are always bounded by status, `broadcast_id`, a
  recent id range or an indexed date. A full scan once took the DB down
  (`apps/conversations/docs/incidents/2026-06-23_tag-contacts-fullscan-pileup.md`).
