#!/usr/bin/env bash
# Installs the Fluid Motion KWin animation suite for the current user and
# switches KWin over to it. Safe to re-run (upgrades in place).
set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=settings.sh
source "$HERE/settings.sh"

for tool in kpackagetool6 kwriteconfig6 kreadconfig6; do
    command -v "$tool" >/dev/null || { echo "error: $tool not found (KDE Plasma 6 required)" >&2; exit 1; }
done

mkdir -p "$STATE_DIR"
if [[ -f "$KWINRC" ]]; then
    backup="$STATE_DIR/kwinrc.backup-$(date +%Y%m%d-%H%M%S)"
    cp -p "$KWINRC" "$backup"
    echo "Backed up kwinrc -> $backup"
fi

# Remember the user's own values (only on first install) so uninstall.sh can
# restore them exactly.
if [[ ! -f "$SAVED" ]]; then
    : > "$SAVED.tmp"
    for entry in "${SETTINGS[@]}"; do
        IFS='|' read -r group key _ <<< "$entry"
        previous="$(kreadconfig6 --file "$KWINRC" --group "$group" --key "$key" --default "$UNSET")"
        printf '%s|%s|%s\n' "$group" "$key" "$previous" >> "$SAVED.tmp"
    done
    mv "$SAVED.tmp" "$SAVED"
fi

for id in "${EFFECTS[@]}"; do
    if kpackagetool6 --type KWin/Effect --list 2>/dev/null | grep -qx "$id"; then
        kpackagetool6 --type KWin/Effect --upgrade "$HERE/$id" >/dev/null
        echo "Upgraded effect $id"
    else
        kpackagetool6 --type KWin/Effect --install "$HERE/$id" >/dev/null
        echo "Installed effect $id"
    fi
done

for entry in "${SETTINGS[@]}"; do
    IFS='|' read -r group key value <<< "$entry"
    kwriteconfig6 --file kwinrc --group "$group" --key "$key" "$value"
done

if kwin_running; then
    # Unload first so upgraded JavaScript is picked up.
    for id in "${EFFECTS[@]}"; do
        kwin_effects unloadEffect "$id" >/dev/null 2>&1 || true
    done
    qdbus6 org.kde.KWin /KWin reconfigure >/dev/null
    apply_plugin_states

    status=0
    for id in "${EXPECTED_LOADED[@]}"; do
        if [[ "$(kwin_effects isEffectLoaded "$id")" == "true" ]]; then
            echo "  ✔ $id active"
        else
            echo "  ✘ $id failed to load (see: journalctl --user -b | grep -i kwin)" >&2
            status=1
        fi
    done
    exit "$status"
else
    echo "KWin is not reachable over D-Bus; changes apply on next login."
fi
