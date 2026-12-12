#!/usr/bin/env bash
# Disables the top-left hot corner that opens Overview when the cursor is
# flung into it. Safe to re-run.
set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=settings.sh
source "$HERE/settings.sh"

for tool in kwriteconfig6 kreadconfig6; do
    command -v "$tool" >/dev/null || { echo "error: $tool not found (KDE Plasma 6 required)" >&2; exit 1; }
done

mkdir -p "$STATE_DIR"
if [[ -f "$KWINRC" ]]; then
    backup="$STATE_DIR/kwinrc.backup-$(date +%Y%m%d-%H%M%S)"
    cp -p "$KWINRC" "$backup"
    echo "Backed up kwinrc -> $backup"
fi

# Remember the user's own values (only on first install) for uninstall.sh.
if [[ ! -f "$SAVED" ]]; then
    : > "$SAVED.tmp"
    for entry in "${SETTINGS[@]}"; do
        IFS='|' read -r group key _ <<< "$entry"
        previous="$(kreadconfig6 --file "$KWINRC" --group "$group" --key "$key" --default "$UNSET")"
        printf '%s|%s|%s\n' "$group" "$key" "$previous" >> "$SAVED.tmp"
    done
    mv "$SAVED.tmp" "$SAVED"
fi

for entry in "${SETTINGS[@]}"; do
    IFS='|' read -r group key value <<< "$entry"
    kwriteconfig6 --file kwinrc --group "$group" --key "$key" "$value"
done
echo "Top-left hot corner disabled (Overview still on Meta+W)"

if kwin_running; then
    kwin_reload
    echo "KWin reconfigured"
else
    echo "KWin is not reachable over D-Bus; changes apply on next login."
fi
