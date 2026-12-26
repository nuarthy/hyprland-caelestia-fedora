#!/usr/bin/env bash
# Installs Hyprland (0.57.x, Lua config) + Caelestia shell/CLI on Fedora 45 and
# copies ONLY the Caelestia hyprland dotfiles.
#
# Your niri/noctalia configs and your fish/gtk/qt/firefox/btop/fastfetch/
# starship/micro configs are NOT touched.
# Run: bash install-caelestia-hyprland.sh

set -euo pipefail

if [ "$(id -u)" -eq 0 ]; then
    echo "Run this as your normal user (it calls sudo only for dnf)." >&2
    exit 1
fi

echo "==> Installing Hyprland stack from pm4rcin/Hyprland (hyprland 0.57.2, uwsm, portal, picker, polkit agent)"
sudo dnf copr enable -y pm4rcin/Hyprland
sudo dnf install -y hyprland hyprland-uwsm uwsm xdg-desktop-portal-hyprland hyprpicker hyprpolkitagent gammastep

echo "==> Installing Caelestia shell + CLI (pulls quickshell-git, libcava, app2unit, gpu-screen-recorder-ui)"
sudo dnf copr enable -y celestelove/caelestia
sudo dnf install -y caelestia-shell caelestia-cli qtengine

echo "==> Copying only the hypr component of caelestia-dots/caelestia"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
git clone --depth 1 https://github.com/caelestia-dots/caelestia.git "$tmp/caelestia"

mkdir -p "$HOME/.config"
if [ -e "$HOME/.config/hypr" ]; then
    backup="$HOME/.config/hypr.bak.$(date +%Y%m%d-%H%M%S)"
    echo "    existing ~/.config/hypr moved to $backup"
    mv "$HOME/.config/hypr" "$backup"
fi
cp -r "$tmp/caelestia/hypr" "$HOME/.config/hypr"
rm -rf "$tmp"
trap - EXIT

echo "==> Initialising the Caelestia colour scheme"
caelestia scheme set -n dynamic || true

chmod +x "$HOME/.config/caelestia/hypr-gestures.sh" 2>/dev/null || true
chmod +x "$HOME/Scripts/caelestia-toggle-theme.sh" "$HOME/Scripts/caelestia-screenshot-all.sh" 2>/dev/null || true

cat <<'EOF'

Done.

Your custom files (already in place, kept across updates):
  ~/.config/caelestia/hypr-vars.lua   (apps, cursor, touchpad, gaps, opacity)
  ~/.config/caelestia/hypr-user.lua   (scrolling layout, monitors, niri keymap, startup apps)
  ~/.config/caelestia/hypr-gestures.sh (touchscreen edge gestures for Hyprland)
  ~/Scripts/caelestia-toggle-theme.sh  (Super+Shift+C in Hyprland)
  ~/Scripts/caelestia-screenshot-all.sh

Switch sessions: log out, then in GDM pick:
  - "Niri"                     -> your current niri + noctalia
  - "Hyprland (uwsm-managed)"  -> hyprland + caelestia (same startup apps/systemd services)

Keep "Hyprland (uwsm-managed)": it starts the same graphical-session services
and XDG autostart apps as niri. noctalia.service now only starts with niri.service.
EOF
