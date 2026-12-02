#!/usr/bin/env bash
# Installs Faro (the FunnelChat team assistant) into the Hermes of the current user.
#   - github-mcp-server (official, pinned version, checksum verified) in ~/.local/bin, always in --read-only mode
#   - the GitHub token in ~/.hermes/secrets/github-readonly (chmod 600), never in config.yaml
#   - SOUL.md and the skills into ~/.hermes (backs up the previous SOUL.md)
#   - the `github` MCP server in ~/.hermes/config.yaml (only if there is no mcp_servers block yet; otherwise prints it)
# Run it again after `git pull` to update SOUL.md and the skills. It never touches your other Hermes settings.
#
# Usage:  ./install.sh          (asks for the token the first time)
#         GITHUB_READONLY_TOKEN=github_pat_... ./install.sh
set -euo pipefail

SRC="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
HERMES="$HOME/.hermes"
BIN="$HOME/.local/bin"
MCP_VERSION="2.3.0"
TOOLSETS="repos,issues,pull_requests,actions"

[ "$(id -u)" = "0" ] && { echo "Run this as the user that runs Hermes, not as root."; exit 1; }
[ -d "$HERMES" ] || { echo "No $HERMES: install Hermes first."; exit 1; }
mkdir -p "$BIN" "$HERMES/secrets" "$HERMES/skills"
chmod 700 "$HERMES/secrets"

# 1. GitHub MCP server (read-only)
if ! "$BIN/github-mcp-server" --version 2>/dev/null | grep -q "$MCP_VERSION"; then
  case "$(uname -m)" in x86_64) ARCH=x86_64 ;; aarch64|arm64) ARCH=arm64 ;; *) echo "Unsupported CPU $(uname -m)"; exit 1 ;; esac
  TMP="$(mktemp -d)"; trap 'rm -rf "$TMP"' EXIT
  BASE="https://github.com/github/github-mcp-server/releases/download/v$MCP_VERSION"
  FILE="github-mcp-server_Linux_$ARCH.tar.gz"
  echo "Downloading github-mcp-server v$MCP_VERSION…"
  curl -fsSL -o "$TMP/$FILE" "$BASE/$FILE"
  curl -fsSL -o "$TMP/checksums.txt" "$BASE/github-mcp-server_${MCP_VERSION}_checksums.txt"
  (cd "$TMP" && grep " $FILE\$" checksums.txt | sha256sum -c --quiet -) || { echo "Checksum mismatch: aborting."; exit 1; }
  tar -xzf "$TMP/$FILE" -C "$TMP" github-mcp-server
  install -m 755 "$TMP/github-mcp-server" "$BIN/github-mcp-server"
fi

# 2. Token (read-only, kept out of config.yaml)
TOKEN_FILE="$HERMES/secrets/github-readonly"
if [ ! -s "$TOKEN_FILE" ]; then
  TOKEN="${GITHUB_READONLY_TOKEN:-}"
  if [ -z "$TOKEN" ]; then
    read -r -s -p "GitHub read-only token (input hidden): " TOKEN; echo
  fi
  [ -n "$TOKEN" ] || { echo "No token given."; exit 1; }
  (umask 077; printf '%s' "$TOKEN" > "$TOKEN_FILE")
fi
chmod 600 "$TOKEN_FILE"

# 3. Wrapper: Hermes starts this; it adds the token and forces --read-only
cat > "$BIN/github-mcp-readonly" <<EOF
#!/bin/sh
GITHUB_PERSONAL_ACCESS_TOKEN="\$(cat "$TOKEN_FILE")" exec "$BIN/github-mcp-server" stdio --read-only --toolsets $TOOLSETS
EOF
chmod 755 "$BIN/github-mcp-readonly"

# 4. Personality and skills
if [ -f "$HERMES/SOUL.md" ] && ! cmp -s "$SRC/SOUL.md" "$HERMES/SOUL.md"; then
  cp "$HERMES/SOUL.md" "$HERMES/SOUL.md.bak-$(date +%Y%m%d-%H%M%S)"
fi
cp "$SRC/SOUL.md" "$HERMES/SOUL.md"
mkdir -p "$HERMES/skills/funnelchat"
cp -r "$SRC/skills/funnelchat/." "$HERMES/skills/funnelchat/"

# 5. MCP server in config.yaml
BLOCK="mcp_servers:
  github:
    command: \"$BIN/github-mcp-readonly\""
CFG="$HERMES/config.yaml"
if [ -f "$CFG" ] && grep -q '^mcp_servers:' "$CFG"; then
  if grep -q 'github-mcp-readonly' "$CFG"; then
    echo "config.yaml already has the github MCP server."
  else
    echo; echo "Your config.yaml already has an mcp_servers block. Add this server inside it by hand:"
    echo "  github:"; echo "    command: \"$BIN/github-mcp-readonly\""
  fi
else
  [ -f "$CFG" ] && cp "$CFG" "$CFG.bak-$(date +%Y%m%d-%H%M%S)"
  printf '\n%s\n' "$BLOCK" >> "$CFG"
  echo "Added the github MCP server to config.yaml."
fi

echo
echo "Faro installed. Next:"
echo "  1. Check GitHub access:  $BIN/github-mcp-readonly </dev/null  (should start and wait; Ctrl+C to exit)"
echo "  2. Talk to it:            hermes    then ask: ¿qué PRs mergeó Jerry hoy?"
echo "  3. Telegram:              hermes gateway setup   (only your Telegram user allowed)"
