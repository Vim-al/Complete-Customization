# Shared configuration for install.sh / uninstall.sh (sourced, not executed).

APP_NAME="GitHub Copilot"
APP_ID="github-copilot"

APP_DIR="$HOME/Applications"
APPIMAGE="$APP_DIR/GitHub-Copilot.AppImage"
DEFAULT_SOURCE="$HOME/Downloads/GitHub-Copilot-linux-x64.AppImage"

DATA_HOME="${XDG_DATA_HOME:-$HOME/.local/share}"
DESKTOP_DIR="$DATA_HOME/applications"
# Named after the window's Wayland app_id ("github") so KDE ties the running
# window, taskbar pin and Alt-Tab icon to this launcher.
DESKTOP_FILE="$DESKTOP_DIR/github.desktop"
ICON_ROOT="$DATA_HOME/icons/hicolor"

# The app writes these itself on launch, pointing at $APPIMAGE.
HANDLER_FILE="$DESKTOP_DIR/github-handler.desktop"
APP_GENERATED_FILE="$DESKTOP_DIR/com.github.githubapp.desktop"
SCHEMES=(gh ghapp github-app)

# hicolor size|path inside the AppImage
ICONS=(
    "32x32|usr/lib/GitHub Copilot/icons/32x32.png"
    "64x64|usr/lib/GitHub Copilot/icons/64x64.png"
    "128x128|usr/lib/GitHub Copilot/icons/128x128.png"
    "256x256|usr/lib/GitHub Copilot/icons/128x128@2x.png"
    "512x512|usr/lib/GitHub Copilot/icons/icon.png"
)

refresh_desktop_caches() {
    update-desktop-database "$DESKTOP_DIR" >/dev/null 2>&1 || true
    gtk-update-icon-cache -q -t "$ICON_ROOT" >/dev/null 2>&1 || true
    command -v kbuildsycoca6 >/dev/null && kbuildsycoca6 --noincremental >/dev/null 2>&1 || true
}
