#!/usr/bin/env bash
# Usage: notify.sh done|ask
# Receives the Copilot CLI hook payload on stdin. Plays a sound and returns
# no output, so the CLI keeps its default behaviour.

source "$(dirname "$0")/../settings.sh"

input=$(cat)

if [ "$1" = "ask" ]; then
  # preToolUse fires for every tool call; only alert when Copilot asks the user.
  tool=$(printf '%s' "$input" | jq -r '.toolName // empty')
  [ "$tool" = "ask_user" ] || exit 0
  sound=$SOUND_ASK
else
  sound=$SOUND_DONE
fi

if command -v paplay >/dev/null 2>&1; then
  (paplay "$sound" >/dev/null 2>&1 &)
fi
exit 0
