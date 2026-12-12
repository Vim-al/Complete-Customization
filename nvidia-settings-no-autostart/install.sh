#!/usr/bin/env bash
# Hides the system nvidia-settings autostart entry for this user via an XDG
# override (Hidden=true). No sudo needed. Safe to re-run.
set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=settings.sh
source "$HERE/settings.sh"

mkdir -p "$AUTOSTART_DIR" "$STATE_DIR"

# Keep any pre-existing user override (only on first install) for uninstall.sh.
if [[ -f "$OVERRIDE" ]] && ! grep -qx "$MARKER" "$OVERRIDE" && [[ ! -f "$BACKUP" ]]; then
    cp -p "$OVERRIDE" "$BACKUP"
    echo "Backed up existing override -> $BACKUP"
fi

cat > "$OVERRIDE" <<EOF
[Desktop Entry]
Type=Application
Name=NVIDIA X Server Settings
Hidden=true
$MARKER
EOF
echo "nvidia-settings autostart disabled (takes effect next login)"
