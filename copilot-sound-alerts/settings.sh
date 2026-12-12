#!/usr/bin/env bash
# Sounds and paths used by the Copilot sound alert module.

SOUND_DONE=/usr/share/sounds/freedesktop/stereo/complete.oga
SOUND_ASK=/usr/share/sounds/freedesktop/stereo/message-new-instant.oga

VSCODE_SETTINGS="${HOME}/.config/Code/User/settings.json"
VSCODE_KEY="accessibility.signals.chatUserActionRequired"

COPILOT_HOOKS_DIR="${COPILOT_HOME:-$HOME/.copilot}/hooks"
HOOK_FILE="${COPILOT_HOOKS_DIR}/sound-alerts.json"
