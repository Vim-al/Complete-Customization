# nvidia-settings-no-autostart
Stops `nvidia-settings --load-config-only` from running at login. On a Wayland session (with no `~/.nvidia-settings-rc`) it has nothing to apply and just exits 1, leaving a failed `app-nvidia\x2dsettings\x2dautostart@autostart.service` in the user journal every boot.
Done per-user with a `Hidden=true` override in `~/.config/autostart/`; the system file in `/etc/xdg/autostart/` is untouched.
`./install.sh` to apply, `./uninstall.sh` to restore. Takes effect on next login.
