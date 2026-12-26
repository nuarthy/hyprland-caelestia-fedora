#!/bin/bash
# Fuzzel wallpaper picker for Caelestia (counterpart of the Noctalia wallpaper panel).
# Uses the same directory as Caelestia/Noctalia: ~/Pictures/Wallpapers (or $CAELESTIA_WALLPAPERS_DIR).

dir="${CAELESTIA_WALLPAPERS_DIR:-$HOME/Pictures/Wallpapers}"

choice=$(find "$dir" -type f \( -iname '*.png' -o -iname '*.jpg' -o -iname '*.jpeg' -o -iname '*.webp' -o -iname '*.gif' -o -iname '*.bmp' \) 2>/dev/null \
    | sed "s|^$dir/||" | sort \
    | fuzzel --dmenu --width 46 --prompt "Wallpaper ❯ ")

[ -n "$choice" ] && caelestia wallpaper -f "$dir/$choice"
