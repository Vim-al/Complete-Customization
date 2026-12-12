# Shared configuration for install.sh / uninstall.sh (sourced, not executed).

ENTRY="nvidia-settings-autostart.desktop"
AUTOSTART_DIR="${XDG_CONFIG_HOME:-$HOME/.config}/autostart"
OVERRIDE="$AUTOSTART_DIR/$ENTRY"
STATE_DIR="${XDG_STATE_HOME:-$HOME/.local/state}/nvidia-settings-no-autostart"
BACKUP="$STATE_DIR/$ENTRY.previous"
# Tags the override so uninstall.sh only ever removes a file this module wrote.
MARKER="X-Complete-Customization=nvidia-settings-no-autostart"
