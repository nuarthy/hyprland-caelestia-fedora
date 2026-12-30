#!/usr/bin/env bash
# Fedora 45+: Hyprland (0.57.x, Lua config) + Caelestia shell/CLI + Hyprspace.
#
# Run as your normal user (the script calls sudo only for dnf):
#   ./install.sh
#
# Existing Hyprland/Caelestia configs are backed up under
# ~/.config-backups/hyprland-caelestia-<timestamp>/ before being replaced.

set -euo pipefail

if [ "$(id -u)" -eq 0 ]; then
    echo "Run this as your normal user, not root (it calls sudo only for dnf)." >&2
    exit 1
fi

repo_root="$(cd "$(dirname "$(readlink -f "$0")")" && pwd)"
files="$repo_root/files"

command -v dnf >/dev/null 2>&1 || { echo "dnf is required (Fedora)." >&2; exit 1; }
command -v sudo >/dev/null 2>&1 || { echo "sudo is required." >&2; exit 1; }
[ -d "$files/.config/hypr" ] || { echo "Missing repo files/ directory; run from the repository checkout." >&2; exit 1; }

echo "==> Requesting sudo password"
sudo -v

echo "==> Enabling COPR repositories"
sudo dnf copr enable -y pm4rcin/Hyprland
sudo dnf copr enable -y celestelove/caelestia
# luciole-git (the Caelestia/Noctalia file chooser used by the portal config)
sudo dnf copr enable -y lemmy/favorites

echo "==> Installing Hyprland, Caelestia, Luciole and build dependencies"
sudo dnf install -y \
    hyprland hyprland-uwsm uwsm \
    xdg-desktop-portal xdg-desktop-portal-gtk xdg-desktop-portal-hyprland \
    hyprpicker hyprpolkitagent gammastep \
    caelestia-shell caelestia-cli qtengine luciole-git \
    jq grim slurp wl-clipboard cliphist fuzzel libnotify \
    gcc-c++ make git curl pkgconf-pkg-config \
    pixman-devel libdrm-devel pango-devel cairo-devel libinput-devel \
    systemd-devel wayland-devel libxkbcommon-devel glslang-devel lua-devel \
    hyprland-devel

backup_dir="$HOME/.config-backups/hyprland-caelestia-$(date +%Y%m%d-%H%M%S)"
backup_path() {
    local rel="$1"
    [ -e "$HOME/$rel" ] || return 0
    mkdir -p "$backup_dir/$(dirname "$rel")"
    cp -a "$HOME/$rel" "$backup_dir/$rel"
}

echo "==> Backing up existing configs to $backup_dir"
for rel in \
    .config/hypr \
    .config/caelestia \
    .config/quickshell/caelestia \
    .config/qtengine \
    .config/gtk-3.0 \
    .config/gtk-4.0 \
    .config/qt5ct \
    .config/qt6ct \
    .config/kdeglobals \
    .config/xdg-desktop-portal/hyprland-portals.conf \
    .config/systemd/user/caelestia-app-theme-sync.path \
    .config/systemd/user/caelestia-app-theme-sync.service \
    .config/systemd/user/caelestia-scheme-reload.path \
    .config/systemd/user/caelestia-scheme-reload.service \
    .config/systemd/user/caelestia-powerkey-inhibit.service \
    .config/systemd/user/bluez-agent.service \
    .local/bin/caelestia \
    .local/bin/bluez-agent \
    .local/bin/hypr-monitors; do
    backup_path "$rel"
done
for s in caelestia-screenshot-all.sh caelestia-sync-app-theme.sh caelestia-toggle-theme.sh caelestia-wallpaper-picker.sh helium-webgpu-fallback.sh ocr-snap.sh; do
    backup_path "Scripts/$s"
done

echo "==> Installing Hyprland + Caelestia configs"
mkdir -p "$HOME/.config" "$HOME/.local/bin" "$HOME/Scripts"

rm -rf "$HOME/.config/hypr"
cp -a "$files/.config/hypr" "$HOME/.config/hypr"

rm -rf "$HOME/.config/caelestia"
cp -a "$files/.config/caelestia" "$HOME/.config/caelestia"

# Caelestia shell: copy the packaged shell, then overlay our patched QML files.
[ -d /etc/xdg/quickshell/caelestia ] || { echo "caelestia-shell did not install /etc/xdg/quickshell/caelestia" >&2; exit 1; }
rm -rf "$HOME/.config/quickshell/caelestia"
mkdir -p "$HOME/.config/quickshell"
cp -a /etc/xdg/quickshell/caelestia "$HOME/.config/quickshell/caelestia"
cp -a "$files/.config/quickshell/caelestia/." "$HOME/.config/quickshell/caelestia/"

mkdir -p "$HOME/.config/qtengine"
cp -a "$files/.config/qtengine/." "$HOME/.config/qtengine/"

mkdir -p "$HOME/.config/gtk-3.0" "$HOME/.config/gtk-4.0" "$HOME/.config/qt5ct" "$HOME/.config/qt6ct"
cp -a "$files/.config/gtk-3.0/." "$HOME/.config/gtk-3.0/"
cp -a "$files/.config/gtk-4.0/." "$HOME/.config/gtk-4.0/"
cp -a "$files/.config/qt5ct/." "$HOME/.config/qt5ct/"
cp -a "$files/.config/qt6ct/." "$HOME/.config/qt6ct/"
cp -a "$files/.config/kdeglobals" "$HOME/.config/kdeglobals"

mkdir -p "$HOME/.config/xdg-desktop-portal"
cp -a "$files/.config/xdg-desktop-portal/hyprland-portals.conf" "$HOME/.config/xdg-desktop-portal/hyprland-portals.conf"

mkdir -p "$HOME/.config/systemd/user"
cp -a "$files/.config/systemd/user/caelestia-app-theme-sync.path" \
      "$files/.config/systemd/user/caelestia-app-theme-sync.service" \
      "$files/.config/systemd/user/caelestia-scheme-reload.path" \
      "$files/.config/systemd/user/caelestia-scheme-reload.service" \
      "$files/.config/systemd/user/caelestia-powerkey-inhibit.service" \
      "$files/.config/systemd/user/bluez-agent.service" \
      "$HOME/.config/systemd/user/"

install -m 0755 "$files/.local/bin/caelestia" "$HOME/.local/bin/caelestia"
install -m 0755 "$files/.local/bin/bluez-agent" "$HOME/.local/bin/bluez-agent"
install -m 0755 "$files/.local/bin/hypr-monitors" "$HOME/.local/bin/hypr-monitors"
cp -a "$files/Scripts/." "$HOME/Scripts/"
chmod +x "$HOME/Scripts/"*.sh "$HOME/.config/caelestia/hypr-gestures.sh" 2>/dev/null || true

echo "==> Enabling user services (scheme reload + app theme sync + BlueZ pairing agent)"
systemctl --user daemon-reload 2>/dev/null || true
systemctl --user enable --now bluez-agent.service caelestia-powerkey-inhibit.service caelestia-scheme-reload.path caelestia-app-theme-sync.path 2>/dev/null || true
systemctl --user start caelestia-app-theme-sync.service 2>/dev/null || true

echo "==> Initialising Caelestia dynamic colour scheme"
if command -v caelestia >/dev/null 2>&1; then
    caelestia scheme set -n dynamic >/dev/null 2>&1 || true
fi

echo "==> Building Hyprspace plugin"
"$repo_root/hyprspace/build.sh"

echo "==> Restarting xdg-desktop-portal"
systemctl --user restart xdg-desktop-portal.service 2>/dev/null || true

if [ -n "${HYPRLAND_INSTANCE_SIGNATURE:-}" ] && command -v hyprctl >/dev/null 2>&1; then
    echo "==> Reloading the running Hyprland session"
    hyprctl reload >/dev/null 2>&1 || true
fi

cat <<'EOF'

Done!

Next steps:
  * Log out and pick "Hyprland (uwsm-managed)" at GDM if you are not already in it.
  * Monitor layout: ~/.config/caelestia/hypr-user.lua uses Hyprland's
    preferred-mode default. Add/uncomment a per-output hl.monitor({...}) rule
    if you want a fixed mode, scale, position or VRR (example is in the file).
  * Weather location: edit services.weatherLocation in
    ~/.config/caelestia/shell.json.
  * After Hyprland updates, rebuild the plugin with:
      ./hyprspace/build.sh
  * Restart Caelestia shell after config changes:
      caelestia shell -r -d

Optional tools referenced by the keybinds (install separately if wanted):
  ghostty, zed, firefox, vicinae, fcitx5, gamescope, sunbird, warpmod,
  helium (SUPER+B wrapper), tesseract (OCR), lisgd (touchscreen gestures),
  and a Colloid icon theme in ~/.local/share/icons for qtengine.
EOF
