#!/usr/bin/env bash
# Installs the GitHub Copilot AppImage as a regular desktop app: moves it to
# ~/Applications and adds an app-menu launcher, icons and gh:// URL handlers.
# The AppImage itself is kept (not extracted) because the app's auto-updater
# replaces the file at $APPIMAGE in place.
#
# Usage: ./install.sh [path/to/GitHub-Copilot-*.AppImage]
#   Without an argument it uses ~/Downloads/GitHub-Copilot-linux-x64.AppImage,
#   or just re-integrates the already-installed copy. Safe to re-run; pass a
#   newer AppImage to upgrade manually.
set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=settings.sh
source "$HERE/settings.sh"

source_file="${1:-$DEFAULT_SOURCE}"
mkdir -p "$APP_DIR"

if [[ -f "$source_file" && "$(realpath "$source_file")" != "$(realpath -m "$APPIMAGE")" ]]; then
    mv -f "$source_file" "$APPIMAGE"
    echo "Moved $source_file -> $APPIMAGE"
elif [[ ! -f "$APPIMAGE" ]]; then
    echo "error: no AppImage at $source_file and nothing installed at $APPIMAGE" >&2
    exit 1
fi
chmod +x "$APPIMAGE"

# /tmp is RAM-backed on this machine, so unpack the icons on disk.
cache_dir="${XDG_CACHE_HOME:-$HOME/.cache}"
mkdir -p "$cache_dir"
scratch="$(mktemp -d "$cache_dir/$APP_ID-install.XXXXXX")"
trap 'rm -rf "$scratch"' EXIT
(cd "$scratch" && "$APPIMAGE" --appimage-extract 'usr/lib/GitHub Copilot/icons/*' >/dev/null)

for entry in "${ICONS[@]}"; do
    IFS='|' read -r size path <<< "$entry"
    src="$scratch/squashfs-root/$path"
    [[ -f "$src" ]] || { echo "warning: icon $path missing from AppImage" >&2; continue; }
    install -Dm644 "$src" "$ICON_ROOT/$size/apps/$APP_ID.png"
done
echo "Installed icons as '$APP_ID'"

mkdir -p "$DESKTOP_DIR"
cat > "$DESKTOP_FILE" <<EOF
[Desktop Entry]
Type=Application
Name=$APP_NAME
GenericName=AI Coding Agent
Comment=GitHub Copilot desktop app
Exec="$APPIMAGE"
TryExec=$APPIMAGE
Icon=$APP_ID
Terminal=false
Categories=Development;IDE;
Keywords=github;copilot;ai;agent;chat;
StartupNotify=true
StartupWMClass=github
EOF
echo "Created launcher $DESKTOP_FILE"

# Same entry the app registers for itself, repointed at the new location so
# gh:// links work before the first launch from ~/Applications.
cat > "$HANDLER_FILE" <<EOF
[Desktop Entry]
Type=Application
Name=$APP_NAME
Terminal=false
NoDisplay=true
MimeType=x-scheme-handler/gh;x-scheme-handler/ghapp;x-scheme-handler/github-app
Exec="$APPIMAGE" %u
EOF
for scheme in "${SCHEMES[@]}"; do
    # xdg-mime prints a harmless "qtpaths: not found" on KDE; check the result instead.
    xdg-mime default "$(basename "$HANDLER_FILE")" "x-scheme-handler/$scheme" 2>/dev/null
    if [[ "$(xdg-mime query default "x-scheme-handler/$scheme" 2>/dev/null)" != "$(basename "$HANDLER_FILE")" ]]; then
        echo "warning: could not register x-scheme-handler/$scheme" >&2
    fi
done
echo "Registered URL handlers: ${SCHEMES[*]}"

refresh_desktop_caches
echo "Done. Launch '$APP_NAME' from the app menu (restart it if it is already open)."
