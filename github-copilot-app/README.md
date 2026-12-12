# github-copilot-app

Installs the GitHub Copilot desktop AppImage as a normal KDE app with an
app-menu launcher, icons, and `gh://` / `ghapp://` / `github-app://` link handling.

The AppImage stays as a single file instead of being extracted. The app's
built-in updater replaces the file at `$APPIMAGE`, so extracting it would
break auto-updates.

## Usage

```bash
./install.sh                          # uses ~/Downloads/GitHub-Copilot-linux-x64.AppImage
./install.sh path/to/newer.AppImage   # manual upgrade; safe to re-run
./uninstall.sh                        # remove the launcher and icons, keep the AppImage
./uninstall.sh --purge                # also delete the AppImage and URL handlers
```

App data and settings are never touched.

## What it changes

| Path | Purpose |
| --- | --- |
| `~/Applications/GitHub-Copilot.AppImage` | the app (moved from the source path) |
| `~/.local/share/applications/github.desktop` | launcher, named after the window's Wayland app_id `github` so the taskbar, pins, and Alt-Tab match it |
| `~/.local/share/icons/hicolor/*/apps/github-copilot.png` | icons extracted from the AppImage |
| `~/.local/share/applications/github-handler.desktop` | URL handler; the app rewrites this itself on every launch |

The app also writes `com.github.githubapp.desktop` (hidden) on its own.
`uninstall.sh --purge` removes it.
