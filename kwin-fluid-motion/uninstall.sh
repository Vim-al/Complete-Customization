#!/usr/bin/env bash
# Removes the Fluid Motion effects and restores the previous KWin settings.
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
    echo "Restored previous KWin settings"
else
    # No record of previous values: fall back to KWin's defaults.
    for entry in "${SETTINGS[@]}"; do
        IFS='|' read -r group key _ <<< "$entry"
        kwriteconfig6 --file kwinrc --group "$group" --key "$key" --delete
    done
    echo "Reset touched KWin settings to defaults"
fi

if kwin_running; then
    for id in "${EFFECTS[@]}"; do
        kwin_effects unloadEffect "$id" >/dev/null 2>&1 || true
    done
fi

for id in "${EFFECTS[@]}"; do
    if kpackagetool6 --type KWin/Effect --list 2>/dev/null | grep -qx "$id"; then
        kpackagetool6 --type KWin/Effect --remove "$id" >/dev/null
        echo "Removed effect $id"
    fi
done

if kwin_running; then
    qdbus6 org.kde.KWin /KWin reconfigure >/dev/null
    apply_plugin_states
    echo "KWin reconfigured"
fi
