# Shared configuration for install.sh / uninstall.sh (sourced, not executed).

CONFIG_HOME="${XDG_CONFIG_HOME:-$HOME/.config}"
DATA_HOME="${XDG_DATA_HOME:-$HOME/.local/share}"
STATE_DIR="${XDG_STATE_HOME:-$HOME/.local/state}/dolphin-kanagawa"
SAVED="$STATE_DIR/previous-settings"
UNSET="__UNSET__"

COLOR_SCHEME="KanagawaDragon"   # assets/<name>.colors and assets/konsole/<name>.*
FALLBACK_COLOR_SCHEME="BreezeDark"
ICON_THEME="Papirus-Dark"
FALLBACK_ICON_THEME="breeze-dark"
FOLDER_COLOR="black"            # graphite; keeps crimson as the only accent. Options: papirus-folders -l
PAPIRUS_TAG="20260801"
PAPIRUS_FOLDERS_REV="0f838ee5679229e3a3e97e3b333c222c9e9615b4"
DARKLY_VERSION="0.5.42"

# Inter ships as "Inter" (static) or "Inter Variable" depending on packaging.
if fc-list : family 2>/dev/null | grep -x "Inter" >/dev/null; then
    UI_FAMILY="Inter"
else
    UI_FAMILY="Inter Variable"
fi
MONO_FAMILY="JetBrains Mono"
qfont() { printf '%s,%s,-1,5,%s,0,0,0,0,0,0,0,0,0,0,1' "$1" "$2" "${3:-400}"; }

PREVIEW_PLUGINS="appimagethumbnail,audiothumbnail,blenderthumbnail,comicbookthumbnail,cursorthumbnail,directorythumbnail,djvuthumbnail,ebookthumbnail,exrthumbnail,ffmpegthumbs,fontthumbnail,gsthumbnail,imagethumbnail,jpegthumbnail,kraorathumbnail,mobithumbnail,opendocumentthumbnail,rawthumbnail,svgthumbnail,textthumbnail,windowsexethumbnail,windowsimagethumbnail"

# file|group|key|value  ("A>B" means nested group [A][B]).
# Colour scheme and icon theme are applied with Plasma's own tools instead
# (see install.sh) because they rewrite many keys at once.
SETTINGS=(
    # Widget style + fonts (all KDE/Qt apps)
    "kdeglobals|KDE|widgetStyle|Darkly"
    "kdeglobals|General|font|$(qfont "$UI_FAMILY" 10)"
    "kdeglobals|General|menuFont|$(qfont "$UI_FAMILY" 10)"
    "kdeglobals|General|toolBarFont|$(qfont "$UI_FAMILY" 10)"
    "kdeglobals|General|smallestReadableFont|$(qfont "$UI_FAMILY" 8)"
    "kdeglobals|General|fixed|$(qfont "$MONO_FAMILY" 10)"
    "kdeglobals|WM|activeFont|$(qfont "$UI_FAMILY" 10 600)"

    # Darkly: frosted Dolphin sidebar, snappier widget animations,
    # animated page transitions, rounder corners, accent line on active tab
    "darklyrc|Style|DolphinSidebarOpacity|60"
    "darklyrc|Style|AnimationsEnabled|true"
    "darklyrc|Style|AnimationsDuration|180"
    "darklyrc|Style|StackedWidgetTransitionsEnabled|true"
    "darklyrc|Style|TabDrawHighlight|true"
    "darklyrc|Common|CornerRadius|8"
    "darklyrc|Windeco|TitleAlignment|AlignCenter"

    # KWin: Darkly window decoration + richer blur behind the sidebar
    "kwinrc|org.kde.kdecoration2|library|org.kde.darkly"
    "kwinrc|org.kde.kdecoration2|theme|Darkly"
    "kwinrc|Plugins|blurEnabled|true"
    "kwinrc|Effect-blur|BlurStrength|10"
    "kwinrc|Effect-blur|NoiseStrength|2"

    # Dolphin behaviour + layout
    "dolphinrc|General|BrowseThroughArchives|true"
    "dolphinrc|General|ShowToolTips|true"
    "dolphinrc|General|AutoExpandFolders|true"
    "dolphinrc|IconsMode|IconSize|64"
    "dolphinrc|IconsMode|PreviewSize|80"
    "dolphinrc|PreviewSettings|Plugins|$PREVIEW_PLUGINS"
    "dolphinrc|VersionControl|enabledPlugins|Git"
    "dolphinrc|MainWindow>Toolbar mainToolBar|ToolButtonStyle|IconOnly"

    # Terminal panel (F4) / Konsole
    "konsolerc|Desktop Entry|DefaultProfile|$COLOR_SCHEME.profile"
)

# Files whose changes should be broadcast to running apps via KConfigWatcher.
NOTIFY_FILES=(kdeglobals)

group_args() {
    local IFS='>' part
    for part in $1; do printf -- '--group\n%s\n' "$part"; done
}

read_setting() {  # file group key
    local args=()
    mapfile -t args < <(group_args "$2")
    kreadconfig6 --file "$1" "${args[@]}" --key "$3" --default "$UNSET"
}

write_setting() {  # file group key value
    local args=() notify=()
    mapfile -t args < <(group_args "$2")
    [[ " ${NOTIFY_FILES[*]} " == *" $1 "* ]] && notify=(--notify)
    if [[ "$4" == "$UNSET" ]]; then
        kwriteconfig6 --file "$1" "${args[@]}" --key "$3" "${notify[@]}" --delete
    else
        kwriteconfig6 --file "$1" "${args[@]}" --key "$3" "${notify[@]}" -- "$4"
    fi
}

darkly_installed() {
    local dir
    for dir in /usr/lib/x86_64-linux-gnu/qt6/plugins /usr/lib64/qt6/plugins /usr/lib/qt6/plugins; do
        [[ -f "$dir/styles/darkly6.so" ]] && return 0
    done
    return 1
}

# Applies an icon theme the way System Settings does (falls back to config).
change_icons() {
    local tool
    for tool in /usr/lib/x86_64-linux-gnu/libexec/plasma-changeicons /usr/libexec/plasma-changeicons /usr/lib/libexec/plasma-changeicons; do
        [[ -x "$tool" ]] && { "$tool" "$1" >/dev/null 2>&1 && return 0; }
    done
    write_setting kdeglobals Icons Theme "$1"
}

kwin_running() {
    command -v qdbus6 >/dev/null && qdbus6 org.kde.KWin /KWin >/dev/null 2>&1
}

# Tell running Qt/KDE apps to reload style, palette, fonts and icons.
broadcast_changes() {
    local type
    # KGlobalSettings::ChangeType: 0 palette, 1 font, 2 style, 4 icons
    for type in 0 1 2 4; do
        dbus-send --session --type=signal /KGlobalSettings \
            org.kde.KGlobalSettings.notifyChange "int32:$type" int32:0 2>/dev/null || true
    done
    dbus-send --session --type=signal /DarklyStyle \
        org.kde.Darkly.Style.reparseConfiguration 2>/dev/null || true
    if kwin_running; then
        qdbus6 org.kde.KWin /KWin reconfigure >/dev/null 2>&1 || true
    fi
}
