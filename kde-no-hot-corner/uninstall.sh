#!/usr/bin/env bash
# Restores the hot-corner settings that were in place before install.sh.
set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=settings.sh
source "$HERE/settings.sh"

if [[ -f "$SAVED" ]]; then
    while IFS='|' read -r group key value; do
        [[ -z "$group" ]] && continue
        if [[ "$value" == "$UNSET" ]]; then
            kwriteconfig6 --file kwinrc --group "$group" --key "$key" --delete
        else
            kwriteconfig6 --file kwinrc --group "$group" --key "$key" "$value"
        fi
    done < "$SAVED"
    rm -f "$SAVED"
    echo "Restored previous hot-corner settings"
else
    for entry in "${SETTINGS[@]}"; do
        IFS='|' read -r group key _ <<< "$entry"
        kwriteconfig6 --file kwinrc --group "$group" --key "$key" --delete
    done
    echo "Reset hot-corner settings to KDE defaults"
fi

if kwin_running; then
    kwin_reload
    echo "KWin reconfigured"
fi
