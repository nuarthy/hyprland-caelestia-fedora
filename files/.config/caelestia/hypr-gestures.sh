#!/usr/bin/env bash
# Hyprland version of ~/.config/niri/niri-gestures.sh.
# Touchscreen edge swipes -> Hyprland focus / Caelestia show-all.

# Focused monitor by default; override with TARGET_OUTPUT=HDMI-A-1 ...
TARGET_OUTPUT="${TARGET_OUTPUT:-$(hyprctl -j monitors 2>/dev/null | jq -r '.[] | select(.focused == true) | .name' 2>/dev/null | head -n1)}"
TARGET_OUTPUT="${TARGET_OUTPUT:-eDP-1}"
LISGD="${LISGD:-$(command -v lisgd 2>/dev/null || echo "$HOME/.local/bin/lisgd")}"

echo "Starting Hyprland gestures daemon for output: $TARGET_OUTPUT..."

detect_touch_device() {
    if [ -e "/dev/input/by-path/platform-AMDI0010:00-event" ]; then
        echo "/dev/input/by-path/platform-AMDI0010:00-event"
        return 0
    fi

    for dev in /sys/class/input/event*; do
        if [ -f "$dev/device/name" ]; then
            name=$(cat "$dev/device/name")
            if [[ "$name" =~ "Touchscreen" ]] || [[ "$name" =~ "ELAN9008" ]]; then
                echo "/dev/input/$(basename "$dev")"
                return 0
            fi
        fi
    done
    return 1
}

DEVICE=$(detect_touch_device)
if [ -z "$DEVICE" ]; then
    echo "Warning: No touchscreen device detected. Gestures disabled." >&2
fi

stop_lisgd() {
    pkill -f "lisgd -d" 2>/dev/null
}

# $1: orientation (0 = normal, 1 = 90, 2 = 180, 3 = 270)
start_lisgd() {
    if [ -z "$DEVICE" ] || [ ! -r "$DEVICE" ]; then
        echo "Touchscreen not readable or missing. Skipping lisgd start." >&2
        return
    fi
    if [ ! -x "$LISGD" ]; then
        echo "lisgd not found at $LISGD. Install lisgd or set LISGD=/path/to/lisgd." >&2
        return
    fi

    stop_lisgd
    sleep 0.1

    local orientation="$1"
    echo "Starting lisgd on $DEVICE with orientation $orientation..."

    "$LISGD" -d "$DEVICE" -o "$orientation" -t 10 -T 5 \
        -g '1,RL,R,*,R,hyprctl dispatch "hl.dsp.focus({ direction = '"'"'right'"'"' })"' \
        -g '1,LR,L,*,R,hyprctl dispatch "hl.dsp.focus({ direction = '"'"'left'"'"' })"' \
        -g '1,DU,B,*,R,hyprctl dispatch "hl.dsp.global('"'"'caelestia:showall'"'"')"' \
        -g '1,UD,T,*,R,hyprctl dispatch "hl.dsp.global('"'"'caelestia:showall'"'"')"' &
}

cleanup() {
    echo "Stopping Hyprland gestures daemon and lisgd..."
    stop_lisgd
    exit 0
}

trap cleanup EXIT INT TERM

echo "Monitoring Hyprland output transform..."
current_transform=""
while true; do
    transform=$(hyprctl -j monitors 2>/dev/null | jq -r --arg out "$TARGET_OUTPUT" '.[] | select(.name == $out) | .transform' 2>/dev/null)
    if [ "$transform" != "$current_transform" ] && [ -n "$transform" ] && [ "$transform" != "null" ]; then
        echo "Hyprland transform changed: $current_transform -> $transform"
        current_transform="$transform"
        case "$transform" in
            "1") orient=1 ;;
            "2") orient=2 ;;
            "3") orient=3 ;;
            *)   orient=0 ;;
        esac
        start_lisgd "$orient"
    fi
    sleep 1
done
