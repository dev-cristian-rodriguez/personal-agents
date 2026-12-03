# Personal agents

Small autonomous agents for everyday personal use, built on the same design as Jerry (FunnelChat's development
agent). Each agent runs on a server with systemd timers. You talk to it on Telegram, it calls Claude when it needs to
think, and every action has an off switch.

| Folder | Agent | What it does |
| --- | --- | --- |
| `mail-agent/` | **Iris** | Reads your inbox. Alerts you on urgent email, leaves reply drafts, sends a morning digest. Never sends email. |
| `task-agent/` | **Atlas** | Runs tasks you schedule in plain language (morning briefing, price checks, weekly research) and sends you the result. |
| `reminder-agent/` | **Remi** | Reminders and to-dos you create by texting it ("recuérdame pagar la luz el 5 a las 9"). |
| `agent-kit/` | — | Shared pieces every agent uses: switches, state, inbox/outbox, Telegram, model calls, jobs. |
| `funnelchat-agents/` | Monitors | Hermes agents that watch FunnelChat in production (broadcasts, automations) from a read-only DB, alert the team and prepare fixes. |
| `jerry-assistants-archived/` | Faro + 3 | **Archived test assistants** (reviewer/supervisor/preparer of Jerry's PRs). Not used anymore; kept for reference. |
| `my-jerry/` | Jerry | Reference copy of Jerry (snapshot of 30-nov-2026, no secrets or data). Kept as is, for study. |

## Same structure as Jerry

```
<agent>/
  README.md        what it does, how it maps to Jerry, setup
  config.toml      settings (no secrets)
  .env.example     which secrets it needs (the real .env is never committed)
  hermes/SOUL.md   who the agent is, if you chat with it through Hermes
  prompts/         what the model is told
  pipeline/        the scripts the timers run
  systemd/         timers and services
  tests/           offline tests (fake model, fake mailbox/chat)
  state/           switches and runtime data (created on the server, ignored by git)
```

## Running the tests

```bash
pip install pytest anthropic
pytest            # from the repo root; my-jerry has its own runner (my-jerry/pipeline/pruebas/correr.sh)
```
