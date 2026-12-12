#!/bin/bash
# Disable auto-suspend, display dimming and screen-off on all power profiles.
set -e
f=~/.config/powermanagementprofilesrc
[ -f "$f" ] && cp -n "$f" "$f.always-awake.bak"
for p in AC Battery LowBattery; do
  kwriteconfig6 --file powermanagementprofilesrc --group $p --group SuspendAndShutdown --key AutoSuspendAction 0
  kwriteconfig6 --file powermanagementprofilesrc --group $p --group Display --key DimDisplayWhenIdle false
  kwriteconfig6 --file powermanagementprofilesrc --group $p --group Display --key TurnOffDisplayWhenIdle false
  kwriteconfig6 --file powermanagementprofilesrc --group $p --group Display --key LockBeforeTurnOffDisplay false
done
qdbus6 org.kde.Solid.PowerManagement /org/kde/Solid/PowerManagement org.kde.Solid.PowerManagement.reparseConfiguration 2>/dev/null || systemctl --user restart plasma-powerdevil.service
echo done
