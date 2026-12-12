# handy-typing-fix
Fixes Handy (speech-to-text) dropping capital letters and Shift-symbols on KDE Wayland
("Yo, I can see it?" came out as "o,  can see it").

Cause: with paste method "Direct" and no typing tool installed, Handy falls back to enigo/XTest
through XWayland. enigo remaps spare keycodes for characters like `Y`, `I` and `?`, and
Wayland apps never see that remap, so those characters are lost.

Fix: installs `ydotool` per-user (no sudo; unpacked from the Ubuntu package into
`~/.local/opt/handy-typing-fix`), runs `ydotoold --mouse-off` as a systemd user service and sets
Handy's typing tool to `ydotool`. `~/.local/bin/ydotool` is a small wrapper that uses a faster
key delay (`KEY_DELAY_MS` in `settings.sh`) and starts the daemon on demand.

- `./install.sh`: apply (restarts Handy; safe to re-run)
- `./test.sh`: types a sample into a temporary Konsole window and checks it
- `./uninstall.sh`: restore Handy's previous typing tool and remove everything

Limitation: ydotool types with the US layout and skips non-ASCII characters (é, —, ₹).
