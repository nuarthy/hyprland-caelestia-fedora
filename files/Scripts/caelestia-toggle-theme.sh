#!/bin/bash
# Toggle the Caelestia colour scheme between light and dark, and sync Vicinae.
# Hyprland/Caelestia counterpart of ~/Scripts/toggle_theme.sh (which is Noctalia-only).

get_mode() {
    caelestia scheme get -m 2>/dev/null | head -n1 | tr -d '[:space:]'
}

MODE=$(get_mode)
if [ "$MODE" = "dark" ]; then
    NEW="light"
else
    NEW="dark"
fi

caelestia scheme set -m "$NEW"

if command -v vicinae >/dev/null 2>&1; then
    case "$NEW" in
        light) vicinae theme set catppuccin-latte ;;
        dark)  vicinae theme set catppuccin-mocha ;;
    esac
fi
