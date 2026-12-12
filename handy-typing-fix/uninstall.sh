#!/usr/bin/env bash
# Restores Handy's previous typing tool and removes the user-local ydotool,
# its wrapper and the ydotoold user service.
set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=settings.sh
source "$HERE/settings.sh"

if [[ -f "$HANDY_SETTINGS" ]]; then
    previous="auto"
    [[ -f "$SAVED" ]] && previous="$(cat "$SAVED")"
    was_running=0
    [[ -n "$(handy_pids)" ]] && was_running=1
    handy_stop
    handy_set_typing_tool "$previous"
    rm -f "$SAVED"
    echo "Handy typing tool restored to: $previous"
    if (( was_running )); then
        handy_start
        echo "Restarted Handy"
    fi
fi

if [[ -f "$UNIT_FILE" ]] && grep -q "$MARKER" "$UNIT_FILE"; then
    systemctl --user disable --now --quiet "$UNIT_NAME" || true
    rm -f "$UNIT_FILE"
    systemctl --user daemon-reload
    echo "Removed $UNIT_NAME"
fi

if [[ -f "$WRAPPER" ]] && grep -q "$MARKER" "$WRAPPER"; then
    rm -f "$WRAPPER"
fi
if [[ -L "$DAEMON_LINK" && "$(readlink "$DAEMON_LINK")" == "$OPT_DIR/ydotoold" ]]; then
    rm -f "$DAEMON_LINK"
fi
rm -rf "$OPT_DIR"
echo "Removed ydotool from $OPT_DIR and $BIN_DIR (settings backups kept in $STATE_DIR)"
