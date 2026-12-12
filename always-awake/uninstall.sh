#!/bin/bash
f=~/.config/powermanagementprofilesrc
if [ -f "$f.always-awake.bak" ]; then mv "$f.always-awake.bak" "$f"; else rm -f "$f"; fi
systemctl --user restart plasma-powerdevil.service
