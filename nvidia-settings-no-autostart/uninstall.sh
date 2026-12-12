#!/usr/bin/env bash
# Removes the override written by install.sh and restores any previous one.
set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=settings.sh
source "$HERE/settings.sh"

if [[ -f "$OVERRIDE" ]] && grep -qx "$MARKER" "$OVERRIDE"; then
    rm -f "$OVERRIDE"
    echo "Removed override $OVERRIDE"
elif [[ -f "$OVERRIDE" ]]; then
    echo "Override at $OVERRIDE was not written by this module; leaving it alone."
fi

if [[ -f "$BACKUP" ]]; then
    mv "$BACKUP" "$OVERRIDE"
    echo "Restored previous override"
fi

echo "nvidia-settings autostart back to system default (takes effect next login)"
