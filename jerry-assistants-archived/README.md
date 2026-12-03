> **ARCHIVED (2026-12-02).** These were test assistants focused on Jerry's PRs. They are not used anymore and
> will not be reinstalled. The current agents live in `../funnelchat-agents/` (production monitoring).
> The paths below (`~/personal-agents/jerry-assistants/...`) no longer exist; the folder was renamed.

# Jerry assistants

Hermes agents that help **Jerry** (FunnelChat's autonomous development agent) from the outside. They don't change
Jerry's code; they connect to it through what it already shares: GitHub and the team's channel.

| Folder | Assistant | What it does | How it runs |
| --- | --- | --- | --- |
| `team-assistant/` | **Faro** | Answers the team's questions about Jerry's work: report status, PRs, what is in production. | Chat |
| `supervisor/` | Supervisor | Watches Jerry: stalls, merges with red CI, risky merges, rollbacks, failed deploys. Daily summary plus alerts. | Scheduled |
| `reviewer/` | PR reviewer | Independent second look at each of Jerry's PRs: tests, risky areas, scope, CI. | Scheduled |
| `preparer/` | Request preparer | Flags incomplete issues with the exact questions to ask; helps people write complete reports. | Scheduled + chat |

They always read GitHub with a read-only token.

**Single switch for writing: `config.env` → `GITHUB_WRITE=true|false`** (default `false`). Change it, then run
`hermes gateway restart`; nothing else to edit or reinstall. With `true` and a **writer token**, the reviewer comments on Jerry's
PRs and opens proposal issues, the preparer asks for missing data and adds or removes `necesita-datos`, and Faro does
either when someone asks in the chat. **None of them can merge, approve, push or deploy.** Three things block it: the
token's permissions, a writer server that only exposes two tools, and the rules in the skills. See
`team-assistant/README.md` → "Los tokens de GitHub".

## How they fit together

They all live in **one Hermes**, the one where Faro is installed:
- Faro's `SOUL.md` is the personality.
- Each assistant adds its skills, plus scheduled jobs (`hermes cron`) that load those skills.
- They share Faro's read-only GitHub access and its channel (Telegram).

```
                 ┌──────────── your Hermes (VPS, user cristian) ────────────┐
team asks ─────► │ Faro (chat)  + skill issue-preparer (interview mode)     │
                 │ cron: supervisor-alerts / supervisor-daily                │ ──► Telegram / team channel
                 │ cron: pr-review                                           │
                 │ cron: issue-triage                                        │
                 └───────────────┬───────────────────────────────────────────┘
                                 │ read-only GitHub (MCP, token read-only)
                                 ▼
                     Funnelchat20/Funnelchat  ◄── Jerry works here
```

## Install (on the VPS, as cristian)

```bash
cd ~/personal-agents && git pull
cd jerry-assistants
./team-assistant/install.sh              # Faro first: personality + read-only GitHub (asks for the token once)
DELIVER=local ./install-assistant.sh all # the other three; local delivery until Telegram is set up
```

Scheduled jobs are created **paused**. For each one:
```bash
hermes cron list
hermes cron run jerry-supervisor-daily       # run it once now and read the result
hermes cron runs <job_id> --limit 5          # see past runs
hermes cron resume jerry-supervisor-daily    # turn it on
```
When Telegram works (`hermes gateway setup`), run `./install-assistant.sh all` again without `DELIVER=local`. Jobs are
recreated paused with Telegram delivery.

## Using the company's Claude pool (claude-tarea)

By default the scheduled jobs think with Hermes' own model. To charge them to the company pool instead, install with
`ENGINE=pool`. See **`pool/README.md`**, which covers the prerequisites (Juan's OK, Claude Code and claude-tarea in token
mode) and how it works.

```bash
ENGINE=pool DELIVER=local ./install-assistant.sh all
```

## Testing

After installing (and after any change to a skill or `SOUL.md`), go through **`TESTING.md`**. It's a checklist per
assistant with what to ask, what it should answer, and safety checks: refusing to write, not leaking the token, and
ignoring instructions inside issues.

## Cost

Every run is one model call. `[SILENT]` runs are short, but they still count. With the default schedules that's about:
- 32 supervisor-alert runs a day;
- 48 PR-review runs a day;
- 16 triage runs a day;
- 1 daily summary.

To lower it, edit the schedule in `<assistant>/cron.tsv` and reinstall, or run
`hermes cron edit <name> --schedule "0 */2 * * *"`.

Jerry's reference copy is in `../my-jerry/`. Never modify it.
