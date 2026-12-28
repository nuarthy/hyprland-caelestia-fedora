#!/bin/bash
# Helium GPU wrapper: prefer the NVIDIA dGPU, fall back to the AMD iGPU, and
# never let the browser end up on the CPU.
#
# Why this exists: without these flags Chromium finds no usable Vulkan device on
# this hybrid setup, so design apps that need WebGPU (for example
# brilliant.design) render on the CPU through SwiftShader and pin a core.
# Measured outcomes, as the WebGL2 UNMASKED_RENDERER string:
#   default                     -> no adapter, SwiftShader (CPU, bad)
#   --use-angle=vulkan          -> AMD iGPU, because ANGLE matches its Vulkan
#                                  device to the DRM node the compositor hands
#                                  it, which is the AMD GPU that drives the panel
#   --use-angle=vulkan, AMD off -> NVIDIA dGPU, but THE WINDOW IS BLANK on niri.
#
# Do NOT force the NVIDIA dGPU for presentation. Chromium's Ozone/Wayland GPU
# process is pinned to the compositor's render node with
# --render-node-override=/dev/dri/renderD128 (the AMD iGPU), while ANGLE Vulkan
# would render on renderD129 (NVIDIA). niri never receives a presentable buffer,
# so you get an empty window with only the niri border. (Dawn/WebGPU compute can
# still use NVIDIA through Vulkan offscreen; it is the swapchain that breaks.)
# Keeping both render and presentation on the AMD iGPU is the working setup, so
# that is now the default. See HELIUM-GPU-NOTES.md.
#
# Every Vulkan lookup hides one driver, so the loader never initialises a driver
# we do not want. That matters when the dGPU is unhealthy: its GSP timeouts are
# 6 s each, and leaving it visible makes every probe and every browser start pay
# that cost.
#
# Preference and fallback, decided at launch:
#   1. AMD iGPU through Vulkan     default; hidden=nvidia_icd says so. The iGPU
#                                   is also the compositor's render node, so the
#                                   swapchain works on Wayland.
#   2. NVIDIA dGPU through Vulkan   opt-in with HELIUM_GPU=dgpu; hidden=radeon_icd.
#                                   Known to show a blank window on niri, kept
#                                   only for offscreen/headless experiments.
#   3. AMD iGPU through ANGLE on GL only when the probe proves that Vulkan has
#                                   no hardware device left, so a failed or slow
#                                   probe can never silently cost you WebGPU
#
# The decision is written to ${XDG_CACHE_HOME:-~/.cache}/helium-gpu-wrapper.log,
# one line per launch, so you can see which GPU the last start picked.
#
# Launch Helium through this wrapper from *every* entry point (menu, PWA app
# windows, terminal). The GPU config belongs to whichever launch starts the
# browser process first: later launches only send a window to the running
# process, so one plain start puts every window after it on the CPU fallback.
# ~/Scripts/reapply-helium-gpu.sh re-points launchers after a Helium update.

# The packaged binary. Override with HELIUM_BIN=/path/to/binary for testing.
if [ -z "${HELIUM_BIN:-}" ]; then
  HELIUM_BIN="/usr/bin/helium"
  # Survive a packaging change that moves the binary.
  [ -x "$HELIUM_BIN" ] || HELIUM_BIN="$(command -v helium 2>/dev/null || echo /usr/bin/helium)"
fi

nvidia_present() {
  # Instant, kernel-side checks: the module is loaded and bound, and the driver
  # ships a Vulkan manifest. Deliberately not nvidia-smi, which can block in
  # uninterruptible sleep when the driver is mid-reset.
  [ -e /dev/nvidia0 ] || return 1
  [ -e /usr/share/vulkan/icd.d/nvidia_icd.x86_64.json ] || return 1
}

# Report what the current environment offers through Vulkan:
#   hw  a hardware device is present
#   cpu devices exist but all of them are CPU (llvmpipe)
#   none the loader produced nothing usable, for example a timeout
vulkan_probe() {
  command -v vulkaninfo >/dev/null 2>&1 || { echo unknown; return; }
  local out
  out=$(timeout 6 vulkaninfo --summary 2>/dev/null)
  if grep -qE 'deviceType *= *PHYSICAL_DEVICE_TYPE_(DISCRETE|INTEGRATED|VIRTUAL)_GPU' <<<"$out"; then
    echo hw
  elif grep -q 'deviceType *=' <<<"$out"; then
    echo cpu
  else
    echo none
  fi
}

# Same probe, retried inside a time budget. A driver that has just come up, or
# one that is timing out, needs a second chance before we write it off.
probe_budget() {
  local deadline=$((SECONDS + 12)) result
  while :; do
    result=$(vulkan_probe)
    # unknown means vulkaninfo is absent: retrying cannot help, and we trust the
    # preference in that case.
    case "$result" in hw|cpu|unknown) echo "$result"; return ;; esac
    [ "$SECONDS" -ge "$deadline" ] && { echo "$result"; return; }
    sleep 2
  done
}

# Which GPU Helium must use, in order of precedence:
#   $HELIUM_GPU              one-off override, e.g. HELIUM_GPU=dgpu
#   ~/.config/helium-gpu-mode  the machine's standing choice, one word
#   igpu                     built-in default
# The file exists so the choice outlives edits to this script. Write "igpu" to
# stay on the AMD iGPU, or "dgpu" to try the NVIDIA path.
mode_file="${XDG_CONFIG_HOME:-$HOME/.config}/helium-gpu-mode"
mode="igpu"
mode_source="the built-in default"
if [ -r "$mode_file" ]; then
  mode="$(tr -d '[:space:]' < "$mode_file")"
  mode_source="$mode_file"
fi
if [ -n "${HELIUM_GPU:-}" ]; then
  mode="$HELIUM_GPU"
  mode_source="HELIUM_GPU"
fi

# Pick one driver to keep, so the loader never initialises the other.
case "$mode" in
  dgpu)
    if nvidia_present; then
      export VK_LOADER_DRIVERS_DISABLE="radeon_icd.x86_64.json"
      gpu="nvidia-dgpu"
    else
      # No usable NVIDIA driver: keep it out of the loader entirely.
      export VK_LOADER_DRIVERS_DISABLE="nvidia_icd.x86_64.json"
      gpu="amd-igpu"
    fi
    ;;
  igpu)
    export VK_LOADER_DRIVERS_DISABLE="nvidia_icd.x86_64.json"
    export __EGL_VENDOR_LIBRARY_FILENAMES=/usr/share/glvnd/egl_vendor.d/50_mesa.json
    gpu="amd-igpu"
    ;;
  *)
    echo "helium-webgpu-fallback: unknown GPU mode '$mode' (from $mode_source; use dgpu or igpu)" >&2
    exit 2
    ;;
esac

probe=$(probe_budget)
if [ "$probe" != hw ] && [ "$probe" != unknown ] && [ "$gpu" = "nvidia-dgpu" ]; then
  # The dGPU did not answer. Hand its turn to the AMD iGPU.
  export VK_LOADER_DRIVERS_DISABLE="nvidia_icd.x86_64.json"
  gpu="amd-igpu"
  export __EGL_VENDOR_LIBRARY_FILENAMES=/usr/share/glvnd/egl_vendor.d/50_mesa.json
  probe=$(probe_budget)
fi

vulkan_flags=(--use-angle=vulkan --enable-features=Vulkan,VulkanFromANGLE,DefaultANGLEVulkan)
if [ "$probe" = "cpu" ]; then
  # Proof that Vulkan has no hardware device left, only software. ANGLE on GL
  # beats software Vulkan, so drop the Vulkan flags in that case only.
  vulkan_flags=()
fi

vulkan_state="on"; [ ${#vulkan_flags[@]} -eq 0 ] && vulkan_state="off (angle on gl)"
log="${XDG_CACHE_HOME:-$HOME/.cache}/helium-gpu-wrapper.log"
printf '%s mode=%s gpu=%s vulkan=%s probe=%s hidden=%s\n' \
  "$(date '+%Y-%m-%d %H:%M:%S')" "$mode" "$gpu" "$vulkan_state" "$probe" \
  "${VK_LOADER_DRIVERS_DISABLE:-none}" > "$log" 2>/dev/null

focus_existing_helium() {
  command -v hyprctl >/dev/null 2>&1 || return 0
  local addr
  addr=$(hyprctl clients -j 2>/dev/null | python3 -c '
import json, sys
try:
    clients = json.load(sys.stdin)
except Exception:
    raise SystemExit(0)
for client in clients:
    if client.get("class") == "helium" and client.get("mapped", True):
        print(client.get("address", ""))
        break
' 2>/dev/null) || return 0
  if [ -n "$addr" ]; then
    hyprctl eval "hl.dispatch(hl.dsp.focus({ window = 'address:${addr}' }))" >/dev/null 2>&1 || true
  fi
}

# Chromium's single-instance forwarding opens URLs in the existing window
# without always raising it on Wayland. Bring the existing Helium window
# forward after a URL handoff; a cold start focuses itself normally.
has_url=false
for arg in "$@"; do
  case "$arg" in
    http://*|https://*|ftp://*|mailto:*|file://*) has_url=true ;;
  esac
done

if $has_url && pgrep -x helium >/dev/null 2>&1; then
  (
    sleep 0.25
    focus_existing_helium
  ) >/dev/null 2>&1 &
  "$HELIUM_BIN" --enable-unsafe-webgpu --use-gl=angle "${vulkan_flags[@]}" "$@"
else
  exec "$HELIUM_BIN" --enable-unsafe-webgpu --use-gl=angle "${vulkan_flags[@]}" "$@"
fi
