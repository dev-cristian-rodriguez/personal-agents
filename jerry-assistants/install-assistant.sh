#!/usr/bin/env bash
# Installs one of Jerry's assistants (supervisor, reviewer, preparer) into the Hermes of the current user.
# They all run on the same Hermes as Faro (team-assistant) and reuse its read-only GitHub access, so install Faro first.
#
#   ./install-assistant.sh supervisor       (or reviewer, preparer, all)
#   DELIVER=local ./install-assistant.sh all   deliver to local files instead of Telegram (before the gateway is set up)
#
# What it does: copies the assistant's skills to ~/.hermes/skills/funnelchat/ and (re)creates its scheduled jobs from
# <assistant>/cron.tsv. Jobs are created PAUSED: test one with `hermes cron run <name>`, then `hermes cron resume <name>`.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
DELIVER="${DELIVER:-telegram}"
TIMEZONE="${TIMEZONE:-America/Bogota}"
ALL=(supervisor reviewer preparer)

usage() { echo "Usage: $0 {supervisor|reviewer|preparer|all}"; exit 1; }
[ $# -eq 1 ] || usage
[ "$(id -u)" = "0" ] && { echo "Run this as the user that runs Hermes, not as root."; exit 1; }
command -v hermes >/dev/null || { echo "hermes not found in PATH."; exit 1; }
[ -x "$HOME/.local/bin/github-mcp-readonly" ] || {
  echo "Install Faro first (team-assistant/install.sh): it sets up the read-only GitHub access these assistants use."
  exit 1; }

install_one() {
  local name="$1" src="$ROOT/$1"
  [ -d "$src" ] || usage
  mkdir -p "$HOME/.hermes/skills/funnelchat"
  cp -r "$src/skills/funnelchat/." "$HOME/.hermes/skills/funnelchat/"
  echo "[$name] skills installed"
  local job schedule skills prompt
  while IFS=$'\t' read -r job schedule skills prompt; do
    if [ -z "$job" ] || [ "${job:0:1}" = "#" ]; then continue; fi
    hermes cron remove "$job" </dev/null >/dev/null 2>&1 || true
    local args=(cron create "$schedule" --timezone "$TIMEZONE" --name "$job" --deliver "$DELIVER"
                --paused --paused-reason "Installed; test with: hermes cron run $job")
    local list s
    IFS=, read -ra list <<< "$skills"
    for s in "${list[@]}"; do args+=(--skill "$s"); done
    args+=("$prompt")
    hermes "${args[@]}" </dev/null
    echo "[$name] job $job created (paused) — $schedule ($TIMEZONE) → $DELIVER"
  done < "$src/cron.tsv"
}

if [ "$1" = "all" ]; then
  for a in "${ALL[@]}"; do install_one "$a"; done
else
  install_one "$1"
fi

echo
echo "Next: hermes cron list   ·   hermes cron run <name>   ·   hermes cron resume <name>"
