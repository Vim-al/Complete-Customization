#!/usr/bin/env bash
# Install (or update) all Nova plasmoids into the user's local Plasma package dir.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
DEST="$HOME/.local/share/plasma/plasmoids"
mkdir -p "$DEST"
for pkg in "$ROOT"/plasmoids/*/; do
    id="$(basename "$pkg")"
    [ -f "$pkg/metadata.json" ] || continue
    rm -rf "${DEST:?}/$id"
    cp -r "$pkg" "$DEST/$id"
    cp "$ROOT"/shared/*.qml "$DEST/$id/contents/ui/"
    echo "installed $id"
done
