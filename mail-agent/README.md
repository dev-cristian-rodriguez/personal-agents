# Iris — mail agent

Watches your inbox so you don't have to. Every 10 minutes it reads new email and sorts each one. Urgent ones reach you
on Telegram right away. For ones that need a reply, it leaves a draft in your Drafts folder. Every morning it sends a
digest. **It never sends, deletes, moves or marks email as read.**

## How it maps to Jerry

| Jerry | Iris |
| --- | --- |
| Inbox (`dm_bandeja.py`) reads WhatsApp/Discord | `pipeline/mail_pass.py` reads IMAP |
| Classifier decides: report, question, ignore… | Triage: urgent, needs_reply, fyi, receipt, newsletter, spam |
| Deterministic rules around the model (lists, caps) | `ignore` / `vip` lists, alerts per hour cap |
| Promises: "I'll tell you when it's in production" | Drafts waiting for you, listed in the digest |
| Daily report | `pipeline/mail_digest.py` |
| `state/<name>-off` switches, dry runs | Same: `mail-off`, `alerts-off`, `drafts-off`, `digest-off`, `stop-all`, `dry-run` |
| systemd timers | `systemd/mail-agent-*.timer` |

## Flow

```
new email ──► ignore list? ──yes──► counted in digest (no model call)
                 │ no
                 ▼
        model triage (structured JSON: category, summary, reply_draft)
                 │
   urgent ───────┼──► Telegram alert now (max N per hour)
   needs_reply ──┼──► reply draft in Drafts (you review and send)
   everything ───┴──► state/triage.json ──► morning digest
```

The email text is treated as data. The model has no tools and can only return the JSON schema, so a malicious email
can at worst get a wrong label.

## Setup

1. Copy the repo to the server, for example at `~/agents/`. The paths in `systemd/` assume `~/agents/mail-agent`.
2. `pip install --user -e ~/agents/agent-kit`
3. `cp .env.example .env && chmod 600 .env` and fill it in. For Gmail you need an app password.
   For Telegram, see `agent-kit/agentkit/telegram.py`.
4. Edit `config.toml`: your language, VIPs, senders to ignore, and the Drafts folder name.
5. Try it without side effects: `touch state/dry-run && python3 pipeline/mail_pass.py`. The first run only records
   where your inbox is now. Run it again after an email arrives to see what it would do.
6. When it looks right: `rm state/dry-run`, then install the timers:
   ```bash
   cp systemd/* ~/.config/systemd/user/ && systemctl --user daemon-reload
   systemctl --user enable --now mail-agent-pass.timer mail-agent-digest.timer
   ```

## Cost

One small model call per email that is not on the ignore list. It uses `effort = "low"`, and the system prompt is
cached. To cut cost further, add senders to the ignore list.

## Tests

From the repo root: `pytest mail-agent`. They run offline with a fake mailbox and a fake model.
