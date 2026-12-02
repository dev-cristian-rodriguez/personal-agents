#!/usr/bin/env bash
# Installs Faro (the FunnelChat team assistant) into the Hermes of the current user.
#   - github-mcp-server (official, pinned version, checksum verified) in ~/.local/bin
#   - two wrappers Hermes starts as MCP servers:
#       github-mcp-readonly  every read tool, server in --read-only mode, token ~/.hermes/secrets/github-readonly
#       github-mcp-writer    ONLY add_issue_comment and issue_write (comment, create/label issues), token
#                            ~/.hermes/secrets/github-writer. No merge, approve, push or workflow tools exist in it.
#   - tokens are kept in ~/.hermes/secrets (chmod 600), never in config.yaml; register/replace them with set-token.sh
#   - SOUL.md and the skills into ~/.hermes (backs up the previous SOUL.md)
#   - both MCP servers in ~/.hermes/config.yaml
# Run it again after `git pull` to update SOUL.md and the skills. It never touches your other Hermes settings.
set -euo pipefail

SRC="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CONF="$(cd "$SRC/.." && pwd)/config.env"   # the single switch file (GITHUB_WRITE=true|false), read at runtime
HERMES="$HOME/.hermes"
BIN="$HOME/.local/bin"
MCP_VERSION="2.3.0"
READ_TOOLSETS="repos,issues,pull_requests,actions"
WRITE_TOOLS="add_issue_comment,issue_write"

[ "$(id -u)" = "0" ] && { echo "Run this as the user that runs Hermes, not as root."; exit 1; }
[ -d "$HERMES" ] || { echo "No $HERMES: install Hermes first."; exit 1; }
mkdir -p "$BIN" "$HERMES/secrets" "$HERMES/skills"
chmod 700 "$HERMES/secrets"

# 1. GitHub MCP server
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

# 2. Tokens (the read-only one is required; the writer one is optional)
[ -s "$HERMES/secrets/github-readonly" ] || "$SRC/set-token.sh" readonly
if [ ! -s "$HERMES/secrets/github-writer" ]; then
  echo
  echo "Optional: a WRITER token lets the assistants comment on PRs/issues and create/label issues (never merge or deploy)."
  echo "Writing is only used when GITHUB_WRITE=true in $CONF."
  read -r -p "Register it now? [y/N] " ans
  if [ "${ans:-n}" = "y" ] || [ "${ans:-n}" = "Y" ]; then "$SRC/set-token.sh" writer; fi
fi
# Older installs kept the read-only token here
[ -s "$HERMES/secrets/github-readonly" ] || { echo "No read-only token: aborting."; exit 1; }

# 3. Wrappers (Hermes and the pool start these; they read the token at start-up)
cat > "$BIN/github-mcp-readonly" <<EOF
#!/bin/sh
GITHUB_PERSONAL_ACCESS_TOKEN="\$(cat "$HERMES/secrets/github-readonly")" exec "$BIN/github-mcp-server" stdio --read-only --toolsets $READ_TOOLSETS
EOF
cat > "$BIN/github-mcp-writer" <<EOF
#!/bin/sh
# Only two tools exist in this server: add_issue_comment and issue_write.
# It refuses to start unless GITHUB_WRITE=true in $CONF and there is a writer token.
grep -qiE '^[[:space:]]*GITHUB_WRITE[[:space:]]*=[[:space:]]*"?true"?[[:space:]]*\$' "$CONF" 2>/dev/null \\
  || { echo "github-mcp-writer: writing is disabled (GITHUB_WRITE in $CONF)" >&2; exit 1; }
[ -s "$HERMES/secrets/github-writer" ] || { echo "github-mcp-writer: no writer token (run set-token.sh writer)" >&2; exit 1; }
GITHUB_PERSONAL_ACCESS_TOKEN="\$(cat "$HERMES/secrets/github-writer")" exec "$BIN/github-mcp-server" stdio --tools $WRITE_TOOLS
EOF
chmod 755 "$BIN/github-mcp-readonly" "$BIN/github-mcp-writer"

# 4. Personality and skills
if [ -f "$HERMES/SOUL.md" ] && ! cmp -s "$SRC/SOUL.md" "$HERMES/SOUL.md"; then
  cp "$HERMES/SOUL.md" "$HERMES/SOUL.md.bak-$(date +%Y%m%d-%H%M%S)"
fi
cp "$SRC/SOUL.md" "$HERMES/SOUL.md"
mkdir -p "$HERMES/skills/funnelchat"
cp -r "$SRC/skills/funnelchat/." "$HERMES/skills/funnelchat/"

# 5. MCP servers in config.yaml (inserted right under mcp_servers:, only the ones that are missing)
CFG="$HERMES/config.yaml"
touch "$CFG"
cp "$CFG" "$CFG.bak-$(date +%Y%m%d-%H%M%S)"
grep -q '^mcp_servers:' "$CFG" || printf '\nmcp_servers:\n' >> "$CFG"
add_server() {  # name wrapper
  if grep -q "$2" "$CFG"; then echo "config.yaml already has $1."; return; fi
  awk -v name="$1" -v cmd="$BIN/$2" '{print} /^mcp_servers:/ {print "  " name ":"; print "    command: \"" cmd "\""}' \
    "$CFG" > "$CFG.tmp" && mv "$CFG.tmp" "$CFG"
  echo "Added MCP server $1 to config.yaml."
}
add_server github github-mcp-readonly
add_server github_write github-mcp-writer

echo
echo "Faro installed. Next:"
echo "  1. hermes gateway restart   (if the gateway is running, so it loads the MCP servers)"
echo "  2. hermes                   then ask: ¿qué PRs mergeó Jerry hoy?"
echo "  3. Replace a token later:   $SRC/set-token.sh readonly|writer"
