#!/usr/bin/env bash
# Applies the Kanagawa Dragon + Darkly look to Dolphin and the rest of KDE for the
# current user. Run `sudo ./system-deps.sh` once first. Safe to re-run.
set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=settings.sh
source "$HERE/settings.sh"

[[ $EUID -ne 0 ]] || { echo "error: run install.sh as your user, not root" >&2; exit 1; }
for tool in kwriteconfig6 kreadconfig6 plasma-apply-colorscheme dbus-send curl; do
    command -v "$tool" >/dev/null || { echo "error: $tool not found (KDE Plasma 6 required)" >&2; exit 1; }
done
darkly_installed || { echo "error: Darkly is not installed. Run: sudo $HERE/system-deps.sh" >&2; exit 1; }
fc-list : family | grep -iE "^Inter( Variable)?$" >/dev/null || echo "warning: Inter font not found (run system-deps.sh); falling back to defaults" >&2

mkdir -p "$STATE_DIR/backups"
stamp="$(date +%Y%m%d-%H%M%S)"
for file in kdeglobals darklyrc kwinrc dolphinrc konsolerc; do
    [[ -f "$CONFIG_HOME/$file" ]] && cp -p "$CONFIG_HOME/$file" "$STATE_DIR/backups/$file.$stamp"
done
echo "Backed up configs -> $STATE_DIR/backups/*.$stamp"

# Remember the user's own values (first install only) for uninstall.sh.
if [[ ! -f "$SAVED" ]]; then
    : > "$SAVED.tmp"
    for entry in "${SETTINGS[@]}" "kdeglobals|General|ColorScheme|" "kdeglobals|Icons|Theme|"; do
        IFS='|' read -r file group key _ <<< "$entry"
        printf '%s|%s|%s|%s\n' "$file" "$group" "$key" "$(read_setting "$file" "$group" "$key")" >> "$SAVED.tmp"
    done
    mv "$SAVED.tmp" "$SAVED"
fi

# Colour scheme + terminal assets
install -Dm644 "$HERE/assets/$COLOR_SCHEME.colors" "$DATA_HOME/color-schemes/$COLOR_SCHEME.colors"
install -Dm644 "$HERE/assets/konsole/$COLOR_SCHEME.colorscheme" "$DATA_HOME/konsole/$COLOR_SCHEME.colorscheme"
install -Dm644 "$HERE/assets/konsole/$COLOR_SCHEME.profile" "$DATA_HOME/konsole/$COLOR_SCHEME.profile"

# Papirus icons, installed per-user so folder colours can change without sudo
if [[ ! -d "$DATA_HOME/icons/$ICON_THEME" && ! -d "/usr/share/icons/$ICON_THEME" ]]; then
    echo "Installing Papirus icons ($PAPIRUS_TAG) into $DATA_HOME/icons"
    curl -fsSL "https://raw.githubusercontent.com/PapirusDevelopmentTeam/papirus-icon-theme/$PAPIRUS_TAG/install.sh" \
        | env DESTDIR="$DATA_HOME/icons" EXTRA_THEMES="$ICON_THEME" TAG="$PAPIRUS_TAG" sh
    touch "$STATE_DIR/papirus-installed-by-us"
fi
if [[ -w "$DATA_HOME/icons/$ICON_THEME" ]]; then
    folders="$STATE_DIR/papirus-folders"
    [[ -x "$folders" ]] || {
        curl -fsSL -o "$folders" "https://raw.githubusercontent.com/PapirusDevelopmentTeam/papirus-folders/$PAPIRUS_FOLDERS_REV/papirus-folders"
        chmod +x "$folders"
    }
    "$folders" -t "$ICON_THEME" -C "$FOLDER_COLOR" >/dev/null
    echo "Papirus folders -> $FOLDER_COLOR"
fi

for entry in "${SETTINGS[@]}"; do
    IFS='|' read -r file group key value <<< "$entry"
    write_setting "$file" "$group" "$key" "$value"
done

plasma-apply-colorscheme "$COLOR_SCHEME" >/dev/null || true
change_icons "$ICON_THEME"
fc-cache -f >/dev/null 2>&1 || true
broadcast_changes

echo "$COLOR_SCHEME applied: Darkly style + decoration, $ICON_THEME ($FOLDER_COLOR folders), $UI_FAMILY / $MONO_FAMILY."
if pid="$(pgrep -u "$USER" -x dolphin | head -1)"; then
    echo "Restart Dolphin to pick up everything:  qdbus6 org.kde.dolphin-$pid /MainApplication quit; dolphin &"
fi
