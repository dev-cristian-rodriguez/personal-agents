#!/usr/bin/env bash
# Registers (or replaces) a GitHub token for Faro and Jerry's assistants.
#
#   ./set-token.sh readonly    token used to READ (Faro in chat, supervisor, every assistant)
#   ./set-token.sh writer      token used to COMMENT on PRs/issues and create/label issues (reviewer, preparer, Faro on request)
#
# The token is asked with hidden input (or taken from GITHUB_TOKEN_VALUE) and saved in ~/.hermes/secrets/github-<kind>
# with chmod 600. It never goes into config.yaml. The MCP wrappers read it every time they start, so after changing it
# you only need to restart the gateway (hermes gateway restart).
#
# Permissions (fine-grained token, resource owner Funnelchat20, only Funnelchat20/Funnelchat):
#   readonly: Contents R, Issues R, Pull requests R, Actions R, Commit statuses R, Metadata R
#   writer:   Contents R, Issues RW, Pull requests RW, Actions R, Commit statuses R, Metadata R
#             (Contents and Actions stay READ-ONLY: that is what makes merging, pushing and deploying impossible)
set -euo pipefail

KIND="${1:-}"
case "$KIND" in readonly|writer) ;; *) echo "Usage: $0 {readonly|writer}"; exit 1 ;; esac
[ "$(id -u)" = "0" ] && { echo "Run this as the user that runs Hermes, not as root."; exit 1; }

DIR="$HOME/.hermes/secrets"
FILE="$DIR/github-$KIND"
mkdir -p "$DIR" && chmod 700 "$DIR"

TOKEN="${GITHUB_TOKEN_VALUE:-}"
if [ -z "$TOKEN" ]; then
  read -r -s -p "GitHub $KIND token (input hidden): " TOKEN; echo
fi
TOKEN="$(printf '%s' "$TOKEN" | tr -d '[:space:]')"
[ -n "$TOKEN" ] || { echo "No token given; nothing changed."; exit 1; }
case "$TOKEN" in github_pat_*|ghp_*) ;; *) echo "That doesn't look like a GitHub token (github_pat_…); nothing changed."; exit 1 ;; esac

[ -s "$FILE" ] && cp "$FILE" "$FILE.prev" && chmod 600 "$FILE.prev"
(umask 077; printf '%s' "$TOKEN" > "$FILE")
chmod 600 "$FILE"
echo "Saved $FILE (600). Previous one, if any: $FILE.prev"

# Quick check against GitHub: can it see the repo, and with which permissions?
if command -v curl >/dev/null; then
  PERMS="$(curl -fsS -H "Authorization: Bearer $TOKEN" https://api.github.com/repos/Funnelchat20/Funnelchat 2>/dev/null \
           | python3 -c 'import sys,json; d=json.load(sys.stdin); print(json.dumps(d.get("permissions",{})))' 2>/dev/null || true)"
  if [ -n "$PERMS" ]; then
    echo "OK: the token can see Funnelchat20/Funnelchat. (Role reported by GitHub: $PERMS — this can be your account's"
    echo "role, not the token's; the token's real limits are the ones you chose when creating it.)"
  else
    echo "⚠️  GitHub did not accept the token for Funnelchat20/Funnelchat (expired, wrong repo, or pending approval)."
  fi
fi
echo "Now restart the gateway so the assistants pick it up:  hermes gateway restart"
