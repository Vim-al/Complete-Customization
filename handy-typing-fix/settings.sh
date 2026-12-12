# Shared configuration for install.sh / uninstall.sh / test.sh (sourced, not executed).

# Delay between ydotool key events (each press and release) in ms. ydotool's
# own default is 12 (about 5 s for a paragraph). Raise this if characters get
# dropped or come out of order. Re-run install.sh after changing it.
KEY_DELAY_MS=4

# Handy setting changed by this module (restored by uninstall.sh).
HANDY_TYPING_TOOL="ydotool"

HANDY_SETTINGS="${XDG_DATA_HOME:-$HOME/.local/share}/com.pais.handy/settings_store.json"
HANDY_UNIT="app-Handy@autostart.service"
HANDY_AUTOSTART="${XDG_CONFIG_HOME:-$HOME/.config}/autostart/Handy.desktop"

OPT_DIR="$HOME/.local/opt/handy-typing-fix"
BIN_DIR="$HOME/.local/bin"
WRAPPER="$BIN_DIR/ydotool"
DAEMON_LINK="$BIN_DIR/ydotoold"
UNIT_NAME="ydotoold.service"
UNIT_FILE="${XDG_CONFIG_HOME:-$HOME/.config}/systemd/user/$UNIT_NAME"
STATE_DIR="${XDG_STATE_HOME:-$HOME/.local/state}/handy-typing-fix"
SAVED="$STATE_DIR/previous-typing-tool"
MARKER="managed-by: handy-typing-fix"
YDOTOOL_SOCKET_PATH="${YDOTOOL_SOCKET:-${XDG_RUNTIME_DIR:-/tmp}/.ydotool_socket}"

handy_pids() {
    pgrep -u "$UID" -x handy || true
}

# Handy keeps settings in memory and rewrites the file, so it must be stopped
# while settings_store.json is edited.
handy_stop() {
    systemctl --user daemon-reload
    if systemctl --user is-active --quiet "$HANDY_UNIT"; then
        systemctl --user stop "$HANDY_UNIT"
    fi
    local pids
    pids="$(handy_pids)"
    [[ -n "$pids" ]] && kill $pids 2>/dev/null || true
    for _ in $(seq 50); do
        [[ -z "$(handy_pids)" ]] && return 0
        sleep 0.1
    done
    echo "error: Handy did not exit" >&2
    return 1
}

handy_start() {
    if [[ -f "$HANDY_AUTOSTART" ]]; then
        systemctl --user daemon-reload
        systemctl --user start "$HANDY_UNIT"
    else
        setsid -f handy >/dev/null 2>&1
    fi
}

handy_get_typing_tool() {
    jq -r '.settings.typing_tool // "auto"' "$HANDY_SETTINGS"
}

# Writes in place (not mv) to keep the file's ownership and permissions.
handy_set_typing_tool() {
    local tmp
    tmp="$(mktemp)"
    jq --arg v "$1" '.settings.typing_tool = $v' "$HANDY_SETTINGS" > "$tmp"
    cat "$tmp" > "$HANDY_SETTINGS"
    rm -f "$tmp"
}
