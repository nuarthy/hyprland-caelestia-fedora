#!/bin/bash
# Sync GTK / Electron / browser light-dark preference with the Caelestia scheme mode.
# Noctalia did this automatically via its "sync gsettings" option; Caelestia's own
# app-theme integrations are disabled in ~/.config/caelestia/cli.json, so we do it here.

state="${XDG_STATE_HOME:-$HOME/.local/state}/caelestia/scheme.json"
mode="$(python3 -c 'import json,sys; print(json.load(open(sys.argv[1])).get("mode","dark"))' "$state" 2>/dev/null || echo dark)"

if [ "$mode" = "light" ]; then
    color_scheme="prefer-light"
    gtk_theme="Adwaita"
else
    color_scheme="prefer-dark"
    gtk_theme="Adwaita-dark"
fi

# Host GTK / Electron / portal settings
gsettings set org.gnome.desktop.interface color-scheme "$color_scheme"
gsettings set org.gnome.desktop.interface gtk-theme "$gtk_theme"
gsettings set org.gnome.desktop.interface icon-theme "Colloid"

# Flatpak Discord Canary cannot see host dconf (Flatpak runs GSettings with the
# keyfile backend), so mirror the same values into its sandboxed keyfile.
discord_keyfile="$HOME/.var/app/com.discordapp.DiscordCanary/config/glib-2.0/settings/keyfile"
if [ -d "$HOME/.var/app/com.discordapp.DiscordCanary" ]; then
    mkdir -p "$(dirname "$discord_keyfile")"
    cat > "$discord_keyfile" <<EOF
[org/gnome/desktop/interface]
color-scheme='$color_scheme'
gtk-theme='$gtk_theme'
icon-theme='Colloid'
EOF
fi
