#!/bin/bash
# Screenshot all monitors (like Noctalia's screenshot-fullscreen all),
# copy to clipboard and save into ~/Pictures/Screenshots.

dir="$HOME/Pictures/Screenshots"
mkdir -p "$dir"
file="$dir/Screenshot from $(date '+%Y-%m-%d %H-%M-%S').png"

if grim "$file"; then
    wl-copy < "$file"
    notify-send -i image-x-generic-symbolic "Screenshot taken" "Saved to $file"
fi
