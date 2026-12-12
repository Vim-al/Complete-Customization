# Shared configuration for install.sh / uninstall.sh (sourced, not executed).

KWINRC="${XDG_CONFIG_HOME:-$HOME/.config}/kwinrc"
STATE_DIR="${XDG_STATE_HOME:-$HOME/.local/state}/kde-no-hot-corner"
SAVED="$STATE_DIR/previous-settings"
UNSET="__NO_HOT_CORNER_UNSET__"

# group|key|value applied on install. 9 = ElectricNone ("No Action"); Plasma 6
# defaults Overview's BorderActivate to 7 (top-left corner).
SETTINGS=(
    "Effect-overview|BorderActivate|9"
)

kwin_running() {
    command -v qdbus6 >/dev/null && qdbus6 org.kde.KWin /KWin >/dev/null 2>&1
}

kwin_reload() {
    qdbus6 org.kde.KWin /KWin reconfigure >/dev/null
    qdbus6 org.kde.KWin /Effects org.kde.kwin.Effects.reconfigureEffect overview >/dev/null 2>&1 || true
}
