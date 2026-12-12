#!/usr/bin/env bash
# Restores the settings that were in place before install.sh.
# --purge also deletes the colour scheme, Konsole profile and (if we
# installed them) the per-user Papirus icons. System packages are left alone;
# remove those with: sudo ./system-deps.sh --remove
set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=settings.sh
source "$HERE/settings.sh"

prev_scheme="$UNSET"
prev_icons="$UNSET"
if [[ -f "$SAVED" ]]; then
    while IFS='|' read -r file group key value; do
        [[ -z "$file" ]] && continue
        case "$file|$group|$key" in
            "kdeglobals|General|ColorScheme") prev_scheme="$value"; continue ;;
            "kdeglobals|Icons|Theme") prev_icons="$value"; continue ;;
        esac
        write_setting "$file" "$group" "$key" "$value"
    done < "$SAVED"
    rm -f "$SAVED"
    echo "Restored previous settings"
else
    for entry in "${SETTINGS[@]}"; do
        IFS='|' read -r file group key _ <<< "$entry"
        write_setting "$file" "$group" "$key" "$UNSET"
    done
    echo "No saved settings found; reset touched keys to defaults"
fi

[[ "$prev_scheme" == "$UNSET" || -z "$prev_scheme" ]] && prev_scheme="$FALLBACK_COLOR_SCHEME"
[[ "$prev_icons" == "$UNSET" || -z "$prev_icons" ]] && prev_icons="$FALLBACK_ICON_THEME"
plasma-apply-colorscheme "$prev_scheme" >/dev/null || true
change_icons "$prev_icons"

if [[ "${1:-}" == "--purge" ]]; then
    rm -f "$DATA_HOME/color-schemes/$COLOR_SCHEME.colors" \
          "$DATA_HOME/konsole/$COLOR_SCHEME.colorscheme" \
          "$DATA_HOME/konsole/$COLOR_SCHEME.profile"
    if [[ -f "$STATE_DIR/papirus-installed-by-us" ]]; then
        rm -rf "$DATA_HOME/icons/Papirus" "$DATA_HOME/icons/$ICON_THEME"
    fi
    rm -rf "$STATE_DIR"
    echo "Removed $COLOR_SCHEME assets"
fi

broadcast_changes
echo "Done. Restart Dolphin (and other open KDE apps) to drop the Darkly style."
