#!/usr/bin/env bash
# Installs the FunnelChat monitoring agents into the Hermes of the current user (run on the VPS as cristian).
#   - fc-tunnel  (+ systemd user service): one SSH connection to the bastion, DB ports on 127.0.0.1 only
#   - fc-sql     read-only query runner;   fc-watch   runs a folder of SQL checks and prints only what is new
#   - one PAUSED Hermes cron job per checks/<area>/ folder (no AI: plain SQL, Hermes delivers the message)
#   - fc-agents-triage (Diagnosticador) and fc-agents-notify (Mensajero), PAUSED, on the company Claude pool
# Checks and config.env are read live from this repo: `git pull` updates them, no reinstall needed.
#   ./install.sh                 install / update everything
#   DELIVER=local ./install.sh   deliver to local files instead of Telegram
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
BIN="$HOME/.local/bin"; SCRIPTS="$HOME/.hermes/scripts"; SECRETS="$HOME/.hermes/secrets"
DELIVER="${DELIVER:-telegram}"; TIMEZONE="${TIMEZONE:-America/Bogota}"
SCHEDULE="${SCHEDULE:-*/10 * * * *}"

[ "$(id -u)" = "0" ] && { echo "Run this as the user that runs Hermes, not as root."; exit 1; }
command -v hermes >/dev/null || { echo "hermes not found in PATH."; exit 1; }
command -v mysql >/dev/null || { echo "Missing the MySQL client: sudo apt install -y mysql-client   (then run this again)"; exit 1; }
mkdir -p "$BIN" "$SCRIPTS" "$SECRETS" "$HOME/.config/systemd/user"
chmod 700 "$SECRETS"

install -m 755 "$ROOT/bin/fc-sql" "$ROOT/bin/fc-tunnel" "$ROOT/bin/fc-pool-task" "$BIN/"
for f in fc-watch fc-agents; do   # bake in where the repo (checks, skills, config.env) lives
  sed "s#@FC_AGENTS_ROOT@#$ROOT#" "$ROOT/bin/$f" > "$BIN/$f" && chmod 755 "$BIN/$f"
done
echo "[bin] fc-sql, fc-tunnel, fc-watch, fc-agents, fc-pool-task installed in $BIN"

if [ ! -s "$SECRETS/funnelchat-db.env" ]; then
  install -m 600 "$ROOT/db/funnelchat-db.env.example" "$SECRETS/funnelchat-db.env"
  echo
  echo "Created $SECRETS/funnelchat-db.env (empty). Fill it in, then run ./install.sh again:"
  echo "  nano $SECRETS/funnelchat-db.env"
  exit 0
fi
chmod 600 "$SECRETS/funnelchat-db.env"

cp "$ROOT/db/fc-tunnel.service" "$HOME/.config/systemd/user/fc-tunnel.service"
systemctl --user daemon-reload
systemctl --user enable --now fc-tunnel.service
systemctl --user restart fc-tunnel.service
echo "[tunnel] fc-tunnel.service enabled (systemctl --user status fc-tunnel)"

for dir in "$ROOT"/checks/*/; do
  area="$(basename "$dir")"; job="fc-watch-$area"
  printf '#!/usr/bin/env bash\nexec "%s/fc-watch" "%s"\n' "$BIN" "${dir%/}" > "$SCRIPTS/$job.sh"
  chmod 755 "$SCRIPTS/$job.sh"
  hermes cron remove "$job" </dev/null >/dev/null 2>&1 || true
  hermes cron create "$SCHEDULE" --timezone "$TIMEZONE" --name "$job" --deliver "$DELIVER" \
    --paused --paused-reason "Installed; test with: hermes cron run $job" --no-agent --script "$job.sh" </dev/null
  echo "[cron] $job created (paused) — $SCHEDULE → $DELIVER"
done

# The two AI agents (company Claude pool via claude-tarea; Hermes' own model is not used)
if command -v claude-tarea >/dev/null && command -v claude >/dev/null; then
  for job in triage notify; do
    name="fc-agents-$job"
    printf '#!/usr/bin/env bash\nexec "%s/fc-agents" %s\n' "$BIN" "$job" > "$SCRIPTS/$name.sh"
    chmod 755 "$SCRIPTS/$name.sh"
    hermes cron remove "$name" </dev/null >/dev/null 2>&1 || true
    hermes cron create "${AGENT_SCHEDULE:-*/30 * * * *}" --timezone "$TIMEZONE" --name "$name" --deliver "$DELIVER" \
      --paused --paused-reason "Installed; test with: hermes cron run $name" --no-agent --script "$name.sh" </dev/null
    echo "[cron] $name created (paused) — ${AGENT_SCHEDULE:-*/30 * * * *} → $DELIVER"
  done
else
  echo "[agents] claude-tarea or claude missing: Diagnosticador and Mensajero not scheduled (fc-watch still works)"
fi

echo
echo "Next:"
echo "  fc-sql --db contacts --table \"SELECT COUNT(*) FROM broadcasts WHERE status = 1\"   # the DB answers"
echo "  fc-watch $ROOT/checks/broadcasts --dry-run --all                                 # every finding, nothing saved"
echo "  hermes cron run fc-watch-broadcasts   then   hermes cron resume fc-watch-broadcasts"
echo "  fc-agents triage --dry-run            # Diagnosticador on what the watcher found (nothing written)"
echo "  fc-agents notify --dry-run            # Mensajero drafts;  fc-agents pending / approve <id> / discard <id>"
