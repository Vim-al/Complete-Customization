#!/usr/bin/env bash
# Enables a sound when Copilot needs you (VS Code) and when the CLI
# finishes or asks a question (Copilot CLI hook).
set -euo pipefail

DIR="$(cd "$(dirname "$0")" && pwd)"
source "$DIR/settings.sh"

command -v jq >/dev/null || { echo "jq is required" >&2; exit 1; }

# VS Code: turn on the chat "user action required" sound.
if [ -f "$VSCODE_SETTINGS" ]; then
  tmp=$(mktemp)
  jq --arg key "$VSCODE_KEY" '. + {($key): {"sound": "on"}}' "$VSCODE_SETTINGS" > "$tmp" \
    || { rm -f "$tmp"; echo "Could not parse $VSCODE_SETTINGS" >&2; exit 1; }
  cat "$tmp" > "$VSCODE_SETTINGS"
  rm -f "$tmp"
  echo "VS Code: set $VSCODE_KEY = on"
fi

# Copilot CLI: user-level hook file pointing at this module's notify script.
mkdir -p "$COPILOT_HOOKS_DIR"
jq -n \
  --arg done "$DIR/hooks/notify.sh done" \
  --arg ask "$DIR/hooks/notify.sh ask" \
  '{version: 1, hooks: {
      agentStop: [{type: "command", bash: $done, timeoutSec: 5}],
      preToolUse: [{type: "command", bash: $ask, timeoutSec: 5}]
  }}' > "$HOOK_FILE"
echo "Copilot CLI: wrote $HOOK_FILE"
echo "Restart Copilot CLI and reload the VS Code window to pick up the changes."
