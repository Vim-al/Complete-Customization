# Complete-Customization

Reversible KDE Plasma / Kubuntu customization modules. Each folder is independent and has
`install.sh` / `uninstall.sh` (read its README or script header first).

| Module | What it does |
|---|---|
| `kwin-fluid-motion` | KWin fluid window animations/geometry scripts |
| `nova-bar` | Custom top bar plasmoids + panel layout (`backup/` holds the original panel config) |
| `dolphin-kanagawa` | Kanagawa theme for Dolphin |
| `kde-no-hot-corner` | Disables screen hot corners |
| `handy-typing-fix` | Typing fix tweaks |
| `always-awake` | Keep the machine from sleeping |
| `nvidia-settings-no-autostart` | Stop nvidia-settings autostart |
| `github-copilot-app` | Copilot app settings |
| `copilot-sound-alerts` | Sound alerts via Copilot hooks |

## Use

```bash
git clone <this repo> && cd Complete-Customization
cd <module> && ./install.sh      # undo with ./uninstall.sh
```

Notes: made for Kubuntu with Plasma. Back up `~/.config` first. `nova-bar/backup` and some
settings are tuned to the author's screen/hardware, so review them before applying. Hardware-specific
modules (nvidia, handy-typing-fix) only make sense if your laptop has the same hardware/software.
