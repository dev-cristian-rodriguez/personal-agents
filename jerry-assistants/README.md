# Jerry assistants

Hermes agents that help **Jerry** (FunnelChat's autonomous development agent) from the outside. They don't change
Jerry's code; they connect to it through what it already shares: GitHub and the team's channel.

| Folder | Agent | What it does | Status |
| --- | --- | --- | --- |
| `team-assistant/` | **Faro** | Answers the team's questions about Jerry's work: status of a report, PRs, what is in production. Read-only. | Ready to install |

Planned:
- **Supervisor**: watches Jerry, sends a daily summary and alerts when something looks wrong.
- **Request preparer**: clarifies incomplete reports with whoever sent them and leaves a complete issue for Jerry.
- **PR reviewer**: gives each of Jerry's PRs an independent second look and comments on GitHub.

Jerry's reference copy is in `../my-jerry/`. Never modify it.
