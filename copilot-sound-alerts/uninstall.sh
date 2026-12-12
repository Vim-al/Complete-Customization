#!/usr/bin/env bash
# Reverts install.sh: removes the CLI hook file and the VS Code setting.
set -euo pipefail

DIR="$(cd "$(dirname "$0")" && pwd)"
source "$DIR/settings.sh"

command -v jq >/dev/null || { echo "jq is required" >&2; exit 1; }

rm -f "$HOOK_FILE"
echo "Copilot CLI: removed $HOOK_FILE"

if [ -f "$VSCODE_SETTINGS" ]; then
  tmp=$(mktemp)
  jq --arg key "$VSCODE_KEY" 'del(.[$key])' "$VSCODE_SETTINGS" > "$tmp" \
    || { rm -f "$tmp"; echo "Could not parse $VSCODE_SETTINGS" >&2; exit 1; }
  cat "$tmp" > "$VSCODE_SETTINGS"
  rm -f "$tmp"
  echo "VS Code: removed $VSCODE_KEY"
fi
