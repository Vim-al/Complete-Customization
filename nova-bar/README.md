# Nova Bar

A full-width floating taskbar for KDE Plasma 6, built from five custom widgets that share one glass "island" design.

| Widget | What it does |
|---|---|
| **Nova Dock** | Centered task manager: magnification wave, live PipeWire window previews (click/middle-click/✕ to close), window highlighting, jump lists, pin/unpin, drag-to-reorder (drag a pinned app off the dock to unpin), launch/attention bounce, per-window indicator dots that stretch into a glowing pill when focused, now-playing equaliser badge, file drops, scroll to cycle windows, Meta+1…9. |
| **Nova Pulse** | CPU / RAM / temperature / network with live sparklines. Click for a dashboard (per-core load, memory, network, storage, thermals & fans, battery, top processes). Middle-click opens System Monitor. |
| **Nova Media** | Now-playing pill tinted with album-art colours, marquee title, hover controls, progress line, scroll for volume. Click for a full player. Collapses when idle. |
| **Nova Clock** | Rolling-digit clock. Popup: greeting, live seconds, day/week/month/year progress, calendar with week numbers. |
| **Nova Spaces** | Overview button (middle-click: Grid) and liquid virtual-desktop dots (filled = has windows). Scroll to switch, hover for “+”. |

Every widget has its own settings (right-click → Configure).

## Commands

```sh
tools/apply.sh     # install widgets + rewire the panel (restarts plasmashell)
tools/install.sh   # reinstall widgets only (then: systemctl --user restart plasma-plasmashell)
tools/restore.sh   # put the original panel back exactly as it was
```

`backup/` holds the original panel configuration used by `restore.sh`.
`tools/dev/` has a virtual pointer and a silent mock media player used for visual testing.
