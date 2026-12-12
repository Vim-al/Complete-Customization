#!/usr/bin/env bash
# Install the Nova plasmoids and rewire the panel. Restarts plasmashell.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
"$ROOT/tools/install.sh"
systemctl --user stop plasma-plasmashell.service
sleep 1
python3 "$ROOT/tools/apply_layout.py"
systemctl --user start plasma-plasmashell.service
echo "Nova applied."
