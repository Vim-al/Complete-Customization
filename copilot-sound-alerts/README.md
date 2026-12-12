# Copilot sound alerts

Plays a sound when Copilot needs you, in both VS Code and the Copilot CLI.

| Surface | Trigger | Sound |
| --- | --- | --- |
| VS Code chat | Tool confirmation waiting for you (`accessibility.signals.chatUserActionRequired` = `on`) | VS Code's built-in sound |
| Copilot CLI | Agent finishes its turn (`agentStop` hook) | `complete.oga` |
| Copilot CLI | Agent asks you a question (`preToolUse` hook, `toolName` = `ask_user`) | `message-new-instant.oga` |

## Install / uninstall

```bash
./install.sh     # then restart Copilot CLI and reload the VS Code window
./uninstall.sh   # removes the hook file and the VS Code setting
```

Sounds and paths are in `settings.sh`.

## Limits

- The CLI hook file lives in `~/.copilot/hooks/sound-alerts.json` and points at `hooks/notify.sh` in this folder. Reinstall if you move the folder.
- The CLI hook events do not cover permission prompts, so approval-only prompts stay silent in the CLI. VS Code is set to `chat.permissions.default: autoApprove`, so approval prompts are rare there.
- VS Code skips the sound if a confirmation arrives more than about 5 seconds after the request, because of browser autoplay limits.
- `uninstall.sh` deletes the VS Code key. If you set it yourself before installing, re-add your value afterwards.
- Requires `jq` and `paplay` (PulseAudio/PipeWire).
