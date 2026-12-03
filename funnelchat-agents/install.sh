#!/usr/bin/env bash
# Installs the FunnelChat monitoring agents into the Hermes of the current user (run on the VPS as cristian).
#   - fc-tunnel  (+ systemd user service): one SSH connection to the bastion, DB ports on 127.0.0.1 only
#   - fc-sql     read-only query runner;   fc-watch   runs a folder of SQL checks and prints only what is new
#   - one PAUSED Hermes cron job per checks/<area>/ folder (no AI: plain SQL, Hermes delivers the message)
#   - fc-agents-triage (Diagnosticador) and fc-agents-notify (Mensajero), PAUSED, on the company Claude pool
#   - fc-follow-watch / fc-follow-review (Vigilante de cuentas), PAUSED
# Cron jobs that already exist are left as they are (active or paused). RECREATE=1 ./install.sh recreates them.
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
for f in fc-watch fc-agents fc-follow; do   # bake in where the repo (checks, skills, config.env) lives
  sed "s#@FC_AGENTS_ROOT@#$ROOT#" "$ROOT/bin/$f" > "$BIN/$f" && chmod 755 "$BIN/$f"
done
echo "[bin] fc-sql, fc-tunnel, fc-watch, fc-agents, fc-follow, fc-pool-task installed in $BIN"

if [ ! -s "$SECRETS/funnelchat-db.env" ]; then
  install -m 600 "$ROOT/db/funnelchat-db.env.example" "$SECRETS/funnelchat-db.env"
  echo
  echo "Created $SECRETS/funnelchat-db.env (empty). Fill it in, then run ./install.sh again:"
  echo "  nano $SECRETS/funnelchat-db.env"
  exit 0
fi
chmod 600 "$SECRETS/funnelchat-db.env"

# Vigilante de cuentas: admin token for impersonation (asked once; replace it any time with `fc-follow set-token`).
if [ ! -s "$SECRETS/fc-admin-token" ] && [ -t 0 ]; then
  echo
  echo "Vigilante de cuentas: token de un usuario ADMIN de FunnelChat, para revisar la cuenta afectada como el cliente."
  echo "Pégalo y pulsa Enter (no se ve en pantalla). Enter vacío = después, con: fc-follow set-token"
  read -rs T || T=""; echo
  if [ -n "$T" ]; then
    (umask 077; printf '%s' "$T" > "$SECRETS/fc-admin-token")
    echo "[secret] token de admin guardado en $SECRETS/fc-admin-token (chmod 600)"
  else
    echo "[secret] sin token de admin: el Vigilante funciona igual, pero sin la vista como el cliente"
  fi
  unset T
fi

cp "$ROOT/db/fc-tunnel.service" "$HOME/.config/systemd/user/fc-tunnel.service"
systemctl --user daemon-reload
systemctl --user enable --now fc-tunnel.service
systemctl --user restart fc-tunnel.service
echo "[tunnel] fc-tunnel.service enabled (systemctl --user status fc-tunnel)"

# make_cron <name> <schedule> <script body>: writes the script; creates the job PAUSED only if it doesn't exist yet.
make_cron() {
  local name="$1" schedule="$2"
  printf '#!/usr/bin/env bash\n%s\n' "$3" > "$SCRIPTS/$name.sh"
  chmod 755 "$SCRIPTS/$name.sh"
  if hermes cron list </dev/null 2>/dev/null | grep -qE "Name: +$name\$"; then
    [ "${RECREATE:-0}" = "1" ] || { echo "[cron] $name already exists (left as it is)"; return; }
    hermes cron remove "$name" </dev/null >/dev/null 2>&1 || true
  fi
  hermes cron create "$schedule" --timezone "$TIMEZONE" --name "$name" --deliver "$DELIVER" \
    --paused --paused-reason "Installed; test with: hermes cron run $name" --no-agent --script "$name.sh" </dev/null
  echo "[cron] $name created (paused) — $schedule → $DELIVER"
}

for dir in "$ROOT"/checks/*/; do
  area="$(basename "$dir")"
  make_cron "fc-watch-$area" "$SCHEDULE" "exec \"$BIN/fc-watch\" \"${dir%/}\""
done
# Vigilante de cuentas: the watch is plain SQL + GitHub reads; the review uses the pool (FOLLOW_AI in config.env).
make_cron fc-follow-watch "$SCHEDULE" "exec \"$BIN/fc-follow\" watch"
make_cron fc-follow-review "${REVIEW_SCHEDULE:-15 * * * *}" "exec \"$BIN/fc-follow\" review"

# The two AI agents (company Claude pool via claude-tarea; Hermes' own model is not used)
if command -v claude-tarea >/dev/null && command -v claude >/dev/null; then
  for job in triage notify; do
    make_cron "fc-agents-$job" "${AGENT_SCHEDULE:-*/30 * * * *}" "exec \"$BIN/fc-agents\" $job"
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
echo "  fc-follow add <user_id> --issue N    # Vigilante: follow the account of a reported error;  fc-follow list"
