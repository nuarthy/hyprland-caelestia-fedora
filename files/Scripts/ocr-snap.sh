#!/usr/bin/env bash
# ocr-snap.sh - OCR text from a screen region (default) or the focused output.
# Usage: ocr-snap.sh [--screen] [--image PATH] [--lang eng+rus+jpn+chi_sim+kor] [--psm 6]
#
# Copies the recognized text with Noctalia's clipboard and shows a preview
# notification. A cancelled selection exits silently.

set -u

default_langs="eng+rus+jpn+chi_sim+kor"
lang="$default_langs"
lang_explicit=0
psm="6"
mode="region"
image=""

while (($# > 0)); do
  case "$1" in
    --screen) mode="screen"; shift ;;
    --region) mode="region"; shift ;;
    --lang) lang="${2:-}"; lang_explicit=1; shift 2 ;;
    --psm) psm="${2:-}"; shift 2 ;;
    --image) image="${2:-}"; mode="image"; shift 2 ;;
    -h | --help)
      sed -n '2,3p' "$0" | sed 's/^# \{0,1\}//'
      exit 0
      ;;
    *)
      printf 'ocr-snap.sh: unknown option: %s\n' "$1" >&2
      exit 2
      ;;
  esac
done

# Keep the values tesseract accepts: language tags and a numeric PSM.
lang="${lang//[^[:alnum:]_+]/}"
psm="${psm//[^0-9]/}"
[[ -z $lang ]] && lang="$default_langs"
[[ -z $psm ]] && psm="6"

# One capture at a time. A second key press while slurp or tesseract is still
# running exits here and leaves the first run alone. The lock dies with the
# process, so a crash never leaves a stale lock behind.
if command -v flock >/dev/null 2>&1; then
  exec 9>"${XDG_RUNTIME_DIR:-/tmp}/noctalia-ocr-snap.lock" || exit 1
  flock -n 9 || exit 0
fi

notify() {
  noctalia msg notification-show "$1" "$2" >/dev/null 2>&1 && return
  notify-send "$1" "$2" >/dev/null 2>&1
}

copy() {
  noctalia msg clipboard-copy "$1" >/dev/null 2>&1 && return
  printf '%s' "$1" | wl-copy
}

command -v tesseract >/dev/null 2>&1 || {
  notify "OCR" "Missing dependency: tesseract"
  exit 1
}
if [[ $mode != image ]]; then
  for tool in slurp grim; do
    command -v "$tool" >/dev/null 2>&1 || {
      notify "OCR" "Missing dependency: $tool"
      exit 1
    }
  done
fi

tmp=""
cleanup() { [[ -n $tmp ]] && rm -f -- "$tmp"; }
trap cleanup EXIT

if [[ $mode == image ]]; then
  if [[ ! -r $image ]]; then
    notify "OCR" "Cannot read image: $image"
    exit 42
  fi
  src="$image"
else
  tmp="$(mktemp "${XDG_RUNTIME_DIR:-/tmp}/noctalia-ocr-XXXXXX.png")" || exit 41
  if [[ $mode == screen ]]; then
    output="$(niri msg --json focused-output 2>/dev/null | jq -r '.name' 2>/dev/null)"
    if [[ -n $output && $output != "null" ]]; then
      grim -o "$output" "$tmp" || {
        notify "OCR" "Screenshot failed (grim)"
        exit 42
      }
    else
      grim "$tmp" || {
        notify "OCR" "Screenshot failed (grim)"
        exit 42
      }
    fi
  else
    # slurp exits non-zero when the selection is cancelled; stay silent then.
    geom="$(slurp)" || exit 0
    [[ -z $geom ]] && exit 0
    grim -g "$geom" "$tmp" || {
      notify "OCR" "Screenshot failed (grim)"
      exit 42
    }
  fi
  src="$tmp"
fi

text="$(tesseract "$src" stdout -l "$lang" --psm "$psm" 2>/dev/null)" || {
  notify "OCR" "Text recognition failed (tesseract)"
  exit 43
}

# The default model set recognizes Latin, Cyrillic, kana, Hangul and Han, but
# tesseract separates every CJK glyph with a space when several CJK models are
# loaded. Re-run with the single script found in the result so the copied text
# is clean; an explicit --lang skips this and is used as given.
if ((lang_explicit == 0)); then
  refined=""
  if grep -qP '[\x{3040}-\x{30FF}]' <<<"$text"; then
    refined="$(tesseract "$src" stdout -l jpn+eng --psm "$psm" 2>/dev/null)"
  elif grep -qP '[\x{AC00}-\x{D7A3}]' <<<"$text"; then
    refined="$(tesseract "$src" stdout -l kor+eng --psm "$psm" 2>/dev/null)"
  elif grep -qP '[\x{4E00}-\x{9FFF}]' <<<"$text"; then
    refined="$(tesseract "$src" stdout -l chi_sim+eng --psm "$psm" 2>/dev/null)"
  fi
  [[ -n $refined ]] && text="$refined"
fi

text="${text#"${text%%[![:space:]]*}"}"
text="${text%"${text##*[![:space:]]}"}"

if [[ -z $text ]]; then
  notify "OCR" "No text recognized in the selection"
  exit 0
fi

preview="${text//$'\n'/ }"
if ((${#preview} > 160)); then
  preview="${preview:0:157}…"
fi

copy "$text"
notify "OCR — copied" "$preview"
