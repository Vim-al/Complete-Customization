#!/usr/bin/env bash
# Restore the panel exactly as it was before Nova was applied.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
systemctl --user stop plasma-plasmashell.service
sleep 1
cp "$ROOT/backup/plasma-org.kde.plasma.desktop-appletsrc" "$HOME/.config/"
cp "$ROOT/backup/plasmashellrc" "$HOME/.config/"
systemctl --user start plasma-plasmashell.service
echo "Original panel restored."
