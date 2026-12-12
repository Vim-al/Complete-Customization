#!/usr/bin/env bash
# System-wide dependencies (needs sudo): the Darkly Qt style + window
# decoration, and the Inter / JetBrains Mono fonts.
# Usage: sudo ./system-deps.sh          (install)
#        sudo ./system-deps.sh --remove (uninstall)
set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=settings.sh
source "$HERE/settings.sh"

[[ $EUID -eq 0 ]] || { echo "Run with sudo: sudo $0 $*" >&2; exit 1; }

if [[ "${1:-}" == "--remove" ]]; then
    apt-get remove -y darkly fonts-inter fonts-jetbrains-mono
    exit 0
fi

. /etc/os-release
deb="darkly-${DARKLY_VERSION}_kubuntu-${VERSION_ID}_amd64.deb"
url="https://github.com/Bali10050/Darkly/releases/download/v${DARKLY_VERSION}/$deb"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT

echo "Downloading $deb"
curl -fL --progress-bar -o "$tmp/$deb" "$url" || {
    echo "No Darkly build for Kubuntu $VERSION_ID; see https://github.com/Bali10050/Darkly/releases" >&2
    exit 1
}
chmod 644 "$tmp/$deb"
chmod 755 "$tmp"

apt-get install -y "$tmp/$deb" fonts-inter fonts-jetbrains-mono
echo "System dependencies installed. Now run ./install.sh (without sudo)."
