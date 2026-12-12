#!/usr/bin/env bash
# Removes the launcher and icons added by install.sh.
#
# Usage: ./uninstall.sh [--purge]
#   --purge  also deletes ~/Applications/GitHub-Copilot.AppImage and the URL
#            handler entries the app registers for itself. App data/settings
#            in ~/.config, ~/.local/share etc. are never touched.
set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=settings.sh
source "$HERE/settings.sh"

purge=false
[[ "${1:-}" == "--purge" ]] && purge=true

rm -f "$DESKTOP_FILE"
for entry in "${ICONS[@]}"; do
    IFS='|' read -r size _ <<< "$entry"
    rm -f "$ICON_ROOT/$size/apps/$APP_ID.png"
done
echo "Removed launcher and icons"

if $purge; then
    rm -f "$APPIMAGE" "$HANDLER_FILE" "$APP_GENERATED_FILE"
    for list in "${XDG_CONFIG_HOME:-$HOME/.config}/mimeapps.list" "$DESKTOP_DIR/mimeapps.list"; do
        [[ -f "$list" ]] && sed -i '/^x-scheme-handler\/\(gh\|ghapp\|github-app\)=github-handler\.desktop;\?$/d' "$list"
    done
    rmdir "$APP_DIR" 2>/dev/null || true
    echo "Deleted $APPIMAGE and its URL handlers"
else
    echo "Kept $APPIMAGE (run with --purge to delete it)"
fi

refresh_desktop_caches
