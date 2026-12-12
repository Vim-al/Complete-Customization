# Shared configuration for install.sh / uninstall.sh (sourced, not executed).

KWINRC="${XDG_CONFIG_HOME:-$HOME/.config}/kwinrc"
STATE_DIR="${XDG_STATE_HOME:-$HOME/.local/state}/fluid-motion"
SAVED="$STATE_DIR/previous-settings"
UNSET="__FLUID_UNSET__"

EFFECTS=(fluid_windows fluid_geometry)

# group|key|value applied on install. Effects sharing an exclusive category
# with ours are switched off so only one animation runs per event.
SETTINGS=(
    "Plugins|scaleEnabled|false"
    "Plugins|fadeEnabled|false"
    "Plugins|glideEnabled|false"
    "Plugins|fluid_windowsEnabled|true"
    "Plugins|maximizeEnabled|false"
    "Plugins|fluid_geometryEnabled|true"
    "Plugins|squashEnabled|false"
    "Plugins|magiclampEnabled|true"
    "Plugins|sheetEnabled|true"
    "Effect-magiclamp|AnimationDuration|320"
)

EXPECTED_LOADED=(fluid_windows fluid_geometry magiclamp sheet)

# EnabledByDefault of every effect toggled above, used to work out the
# effective state when a key is absent from kwinrc.
declare -A PLUGIN_DEFAULTS=(
    [scale]=true [maximize]=true [squash]=true
    [fade]=false [glide]=false [magiclamp]=false [sheet]=false
    [fluid_windows]=false [fluid_geometry]=false
)

kwin_running() {
    command -v qdbus6 >/dev/null && qdbus6 org.kde.KWin /KWin >/dev/null 2>&1
}

kwin_effects() {
    qdbus6 org.kde.KWin /Effects "org.kde.kwin.Effects.$1" "${@:2}"
}

# KWin doesn't (un)load effects on a plain reconfigure; mirror what the
# Desktop Effects settings page does and toggle each one over D-Bus.
apply_plugin_states() {
    local entry group key id enabled
    for entry in "${SETTINGS[@]}"; do
        IFS='|' read -r group key _ <<< "$entry"
        [[ "$group" == "Plugins" && "$key" == *Enabled ]] || continue
        id="${key%Enabled}"
        enabled="$(kreadconfig6 --file kwinrc --group Plugins --key "$key" --default "${PLUGIN_DEFAULTS[$id]:-false}")"
        if [[ "$enabled" == "true" ]]; then
            kwin_effects loadEffect "$id" >/dev/null 2>&1 || true
        else
            kwin_effects unloadEffect "$id" >/dev/null 2>&1 || true
        fi
    done
}
