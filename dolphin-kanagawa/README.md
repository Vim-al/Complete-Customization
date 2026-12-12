# Dolphin Kanagawa

A Kanagawa Dragon look for Dolphin (and the rest of KDE), matched to the
samurai wallpaper (smoke-grey, crimson leaves, cream moon) and built on the
[Darkly](https://github.com/Bali10050/Darkly) Qt style: rounded widgets,
smooth hover/press/page-transition animations, and a frosted, blurred sidebar.

| Piece | What you get |
|---|---|
| **Colours** | `KanagawaDragon.colors`: warm ink-black `#121111` sidebar/header, `#181616` file view, cream `#dcd7ba` text, crimson `#c34043` accent (the only saturated colour), moon-gold `#e6c384` highlights. Dolphin draws selections as a soft 32% accent wash. |
| **Widget style** | Darkly: 180 ms hover/focus fades, animated page transitions, accent line on the active tab, 8 px corners. Dolphin sidebar at 60% opacity with KWin blur behind it. |
| **Window frame** | Darkly decoration with a centred title. The title bar and toolbar share one colour. |
| **Icons** | Papirus-Dark (per-user) with graphite folders, so crimson stays an accent. |
| **Fonts** | Inter for the UI, JetBrains Mono for monospace and the terminal. |
| **Dolphin** | Larger grid (80 px previews), thumbnails for video/PDF/fonts/text/folders/archives, hover tooltips, browse into archives, spring-loaded folders on drag, Git status emblems, icon-only toolbar. |
| **Terminal panel** (F4) | Matching Kanagawa Dragon Konsole profile (JetBrains Mono, hidden scrollbar). |

KDE's global animation speed is left untouched so `kwin-fluid-motion` keeps
its tuning. Wobbly windows was left out because it adds its own throb on
maximize, which would double up with Fluid Geometry's maximize animation.

## Commands

```sh
sudo ./system-deps.sh        # once: Darkly .deb + fonts-inter + fonts-jetbrains-mono
./install.sh                 # apply (safe to re-run), then restart Dolphin
./uninstall.sh               # restore your previous settings exactly
./uninstall.sh --purge       # ...and delete the colour scheme, Konsole profile, Papirus copy
sudo ./system-deps.sh --remove
```

To try another palette, drop `<Name>.colors` + `konsole/<Name>.{colorscheme,profile}`
into `assets/` and set `COLOR_SCHEME`. Everything else you can tweak lives in `settings.sh` as `file|group|key|value`
lines (e.g. `DolphinSidebarOpacity`, `FOLDER_COLOR`, preview size). Edit it,
then re-run `./install.sh`. Previous values are recorded on first install in
`~/.local/state/dolphin-kanagawa/previous-settings`, and every run
snapshots the touched config files into `~/.local/state/dolphin-kanagawa/backups/`.

Fine-tune further in the GUI with `darkly-settings6` (style) or
System Settings → Colors & Themes → Window Decorations → Darkly.

## Handy Dolphin keys

`F4` terminal panel · `F9` Places · `F11` info/preview panel · `F3` split view ·
`Ctrl+T` new tab · `Ctrl+L` editable path · `Ctrl+I` filter · `Ctrl+wheel` zoom ·
`Alt+.` hidden files · `Ctrl+1/2/3` icons/compact/details view.
