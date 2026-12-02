#!/usr/bin/env bash
# Installs one of Jerry's assistants (supervisor, reviewer, preparer) into the Hermes of the current user.
# They all run on the same Hermes as Faro (team-assistant) and reuse its read-only GitHub access, so install Faro first.
#
#   ./install-assistant.sh supervisor                 (or reviewer, preparer, all)
#   DELIVER=local ./install-assistant.sh all          deliver to local files instead of Telegram (before the gateway)
#   ENGINE=pool ./install-assistant.sh all            run the jobs on the company's Claude pool (claude-tarea)
#
# ENGINE decides who does the thinking in the scheduled jobs:
#   hermes (default)  a normal Hermes cron job: Hermes' own model runs the prompt with the skills
#   pool              a no-agent Hermes cron job that calls jerry-pool-job -> jerry-pool-task -> claude-tarea; Hermes'
#                     model is not used, the company pool is. Needs claude-tarea and Claude Code installed (see pool/README.md)
#
# Skills are copied to ~/.hermes/skills/funnelchat/ and jobs are (re)created from <assistant>/cron.tsv, PAUSED:
# test one with `hermes cron run <name>`, then `hermes cron resume <name>`.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
DELIVER="${DELIVER:-telegram}"
TIMEZONE="${TIMEZONE:-America/Bogota}"
ENGINE="${ENGINE:-hermes}"
ALL=(supervisor reviewer preparer)
BIN="$HOME/.local/bin"
SCRIPTS="$HOME/.hermes/scripts"

usage() { echo "Usage: [ENGINE=hermes|pool] [DELIVER=telegram|local] $0 {supervisor|reviewer|preparer|all}"; exit 1; }
[ $# -eq 1 ] || usage
[ "$(id -u)" = "0" ] && { echo "Run this as the user that runs Hermes, not as root."; exit 1; }
command -v hermes >/dev/null || { echo "hermes not found in PATH."; exit 1; }
[ -x "$BIN/github-mcp-readonly" ] || {
  echo "Install Faro first (team-assistant/install.sh): it sets up the read-only GitHub access these assistants use."
  exit 1; }
case "$ENGINE" in
  hermes) ;;
  pool)
    command -v claude-tarea >/dev/null || { echo "ENGINE=pool needs claude-tarea (see pool/README.md)."; exit 1; }
    command -v claude >/dev/null || { echo "ENGINE=pool needs Claude Code (the 'claude' command) installed."; exit 1; }
    for f in jerry-pool-task jerry-pool-job; do   # bake in where the single switch file (config.env) lives
      sed "s#@JERRY_ASSISTANTS_CONF@#$ROOT/config.env#" "$ROOT/pool/$f" > "$BIN/$f" && chmod 755 "$BIN/$f"
    done
    mkdir -p "$SCRIPTS" "$HOME/.hermes/skills/funnelchat"
    cp -r "$ROOT/pool/skills/funnelchat/." "$HOME/.hermes/skills/funnelchat/"
    echo "[pool] jerry-pool-task, jerry-pool-job and the claude-pool skill installed"
    ;;
  *) usage ;;
esac

install_one() {
  local name="$1" src="$ROOT/$1"
  [ -d "$src" ] || usage
  mkdir -p "$HOME/.hermes/skills/funnelchat"
  cp -r "$src/skills/funnelchat/." "$HOME/.hermes/skills/funnelchat/"
  echo "[$name] skills installed"
  local job schedule skills write prompt
  while IFS=$'\t' read -r job schedule skills write prompt; do
    if [ -z "$job" ] || [ "${job:0:1}" = "#" ]; then continue; fi
    hermes cron remove "$job" </dev/null >/dev/null 2>&1 || true
    local args=(cron create "$schedule" --timezone "$TIMEZONE" --name "$job" --deliver "$DELIVER"
                --paused --paused-reason "Installed; test with: hermes cron run $job")
    if [ "$ENGINE" = "pool" ]; then
      # One small script per job (Hermes runs scripts by name, without arguments)
      printf '#!/usr/bin/env bash\nexec "%s/jerry-pool-job" "%s" "%s"\n' "$BIN" "$src/cron.tsv" "$job" > "$SCRIPTS/$job.sh"
      chmod 755 "$SCRIPTS/$job.sh"
      args+=(--no-agent --script "$job.sh")
    else
      local list s
      IFS=, read -ra list <<< "$skills"
      for s in "${list[@]}"; do args+=(--skill "$s"); done
      args+=("$prompt")
    fi
    hermes "${args[@]}" </dev/null
    echo "[$name] job $job created (paused, $ENGINE) — $schedule ($TIMEZONE) → $DELIVER"
  done < "$src/cron.tsv"
}

if [ "$1" = "all" ]; then
  for a in "${ALL[@]}"; do install_one "$a"; done
else
  install_one "$1"
fi

echo
echo "Next: hermes cron list   ·   hermes cron run <name>   ·   hermes cron resume <name>"
