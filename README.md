# Hyprland + Caelestia on Fedora

A Fedora setup for **Hyprland 0.57.x (Lua config)** with the **Caelestia** shell/CLI,
the **Luciole** file chooser, custom keybinds/scripts, and the **Hyprspace**
workspace overview plugin built against the installed Hyprland headers.

## Requirements

- Fedora 45 Workstation (dnf-based, not Silverblue)
- Internet access and a user with `sudo`
- Run as your normal user — the installer only calls `sudo` for `dnf`
- If you are already inside a graphical session, that is fine; the installer
  backs up your existing configs under `~/.config-backups/` first.

## Install

```bash
git clone https://github.com/nuarthy/hyprland-caelestia-fedora.git
cd hyprland-caelestia-fedora
./install.sh
```

Then log out and choose **Hyprland (uwsm-managed)** at GDM.

The installer:

1. Enables the COPR repositories:
   - `pm4rcin/Hyprland` — Hyprland 0.57.x + `hyprland-devel`
   - `celestelove/caelestia` — Caelestia shell/CLI, QtEngine
   - `lemmy/favorites` — `luciole-git`
2. Installs Hyprland + Caelestia + Luciole and the build dependencies.
3. Backs up existing configs and installs the files from `files/`:
   - `~/.config/hypr` (Caelestia Hyprland config, Lua)
   - `~/.config/caelestia` (user vars/keybinds/gestures/shell settings/logo)
   - `~/.config/quickshell/caelestia` (patched Caelestia shell overlay)
   - `~/.config/qtengine`, `~/.config/xdg-desktop-portal/hyprland-portals.conf`
   - user systemd units for scheme reload and app theme sync
   - `~/.local/bin/caelestia` wrapper and `~/Scripts/*.sh`
4. Initialises the dynamic Caelestia colour scheme.
5. Builds **Hyprspace** from upstream `KZDKM/Hyprspace` against your installed
   Hyprland headers and installs it to `~/.local/share/hyprspace/Hyprspace.so`.
6. Restarts `xdg-desktop-portal` and reloads a running Hyprland session.

## What's customized

- **Keymap:** `Alt`-based vim-style focus/move (`Alt+H/J/K/L`), workspace digits
  (`Alt+1..0`), monitor focus/move, width presets, groups, screenshots, media keys.
  `Alt+Shift+H/L` moves the active window within its workspace; at the monitor's
  left/right edge it moves the window to the previous/next workspace of the same
  monitor (directional fallback to other monitors is disabled).
- **Workspaces (fixed per-monitor ranges):** the main monitor owns workspaces
  `1-5` and the secondary monitor owns `6-10`; `Alt+1..0` and `Alt+Shift+1..0`
  focus/move to those fixed workspace IDs. Hyprland workspace rules bind each
  ID to its monitor so shortcuts never jump to the other display. Workspaces
  stay dynamic (empty ones disappear, max 10 total) and are never created past
  `10`. `Alt+Ctrl+H/L` cycle existing workspaces on the current monitor, plus
  **one** empty workspace after its last used one within its range; going right
  again on that empty workspace stops, and once it has a window the next empty
  workspace becomes available. `Alt+Shift+Ctrl+H/L` move the active window and
  create the next workspace on demand. The Caelestia bar workspace scroll and
  indicators follow the same ranges and show one extra empty workspace after
  each monitor's last used one. If a workspace at the range maximum is filled
  while lower slots are free, the top workspaces shift down so the maximum
  stays available as the trailing empty workspace. When only one monitor is
  connected, both ranges combine into `1-10`; the bar pages through them 5 at
  a time, swapping to `6-10` when the active workspace enters `6`.
- **Overview:** `Alt+G` toggles **Hyprspace**, configured to show one trailing
  empty workspace per monitor within its fixed range (capped at 5/10, no
  in-between placeholders), matching the Caelestia bars.
- **Launcher/shell:** `Super+Space` Caelestia launcher, `Super+Comma` Nexus,
  `Super+X` session, `Super+L` lock, `Super+Shift+C` theme toggle,
  `Super+Alt+Ctrl+W` wallpaper picker.
- **Apps:** `Super+T` ghostty, `Super+C` zed, `Super+E` luciole,
  `Super+B` helium GPU wrapper, `Super+V` sunbird, `Super+Shift+X` OCR snap.
- **Portal file picker:** Luciole via
  `~/.config/xdg-desktop-portal/hyprland-portals.conf`.
- **Bluetooth pairing:** `bluez-agent.service` registers a BlueZ
  `NoInputNoOutput` pairing agent for the user session and enables the adapter's
  `Pairable` flag. Quickshell's `BluetoothDevice.pair()` (used by Caelestia's
  "Pair new device" page) does not register an agent itself, so without this
  BlueZ rejects confirmation-required devices such as BLE keyboards with
  `No agent available for request type 2`. If the adapter ever gets stuck in
  `on-disabling` after a failed pairing, reset it with
  `rfkill block bluetooth && rfkill unblock bluetooth`.
- **Displays (Nexus → Displays):** per-monitor resolution/refresh rate, scale,
  rotation, VRR, and a draggable visual layout preview. Dragging snaps monitors
  flush against each other instead of allowing overlap. **Apply & save** writes
  `~/.config/caelestia/hypr-monitors.lua` keyed by EDID description, so each
  monitor keeps its mode/position across reconnects and port changes. The helper
  CLI is `hypr-monitors` (`list`, `apply`, `apply-all`, `remove`); output
  monitors without a saved rule still fall back to Hyprland's preferred mode.
- **Monitor focus/move:** `Alt+N`/`Alt+Period`/`Alt+Comma`/`Alt+M` and the
  `Super+Ctrl` / `Super+Shift+Ctrl` monitor binds pick neighbours by layout
  geometry, so they work even with non-flush monitor positions.
- **Touchscreen gestures:** `~/.config/caelestia/hypr-gestures.sh` (uses `lisgd`;
  auto-detects the focused output and touchscreen device).
- **Caelestia shell patches:** no shadow around drawer windows, icon-button fill
  override, dynamic workspace indicators/scroll with one trailing empty
  workspace, single Bluetooth status icon, and hover-to-open notification
  sidebar from the top-right edge (hovering the top edge still opens the dashboard).

## Adjust after installing

- **Monitor layout:** open Caelestia Nexus → **Displays**, drag monitors into
  place, pick resolution/refresh/scale/rotation/VRR, then click **Apply & save**.
  Rules are stored in `~/.config/caelestia/hypr-monitors.lua` (by EDID
  description) and loaded automatically by `hypr-user.lua`. Unconfigured
  monitors use Hyprland's preferred mode until saved.
- **Weather location:** edit `services.weatherLocation` in
  `~/.config/caelestia/shell.json`.
- **Cursor theme:** `hypr-vars.lua` uses `VivianBLZ`; change `cursorTheme` if you
  do not have it.
- **Hyprspace after a Hyprland update:** rebuild it with:

  ```bash
  ./hyprspace/build.sh
  ```

  Then `hyprctl reload` (or log out/in) to load the rebuilt plugin.

## Optional extras

The keybindings reference a few personal tools that are **not** installed by
`install.sh`. Install them separately or edit `hypr-user.lua` if you do not want
those shortcuts:

- `ghostty`, `zed`, `firefox`, `vicinae`, `fcitx5`, `gamescope`
- `~/.local/share/sunbird/sunbird` (`Super+V`)
- `warpmod`/`warpd` (`Super+M`, `Super+Shift+M`)
- `tesseract` + `tesseract-langpack-*` for OCR (`Super+Shift+X`)
- `helium` from the `v8v88v8v88/helium` COPR for `SUPER+B`
- `lisgd` in `PATH` or `~/.local/bin/lisgd` for touchscreen gestures
- A `Colloid` icon theme in `~/.local/share/icons` for QtEngine

## Repository layout

```text
install.sh                 # full Fedora installer
hyprspace/build.sh         # builds Hyprspace.so from pinned upstream commit
files/                     # files copied into $HOME
  .config/                 # hypr, caelestia, quickshell overrides, qtengine,
                           # portal config, systemd user units
  .local/bin/caelestia     # wrapper: qtengine only for `caelestia shell`
  .local/bin/bluez-agent   # BlueZ pairing agent for Caelestia/Quickshell
  .local/bin/hypr-monitors # monitor config helper used by Nexus -> Displays
  Scripts/                 # caelestia helpers, screenshot/theme/wallpaper scripts
legacy/
  install-caelestia-hyprland.sh  # original minimal installer (kept for reference)
```

## Credits / licenses

- [caelestia-dots/caelestia](https://github.com/caelestia-dots/caelestia) and
  [Caelestia](https://github.com/caelestia-dots) packages — Hyprland dotfiles and
  shell; the bundled shell LICENSE is GPL-3.0 (see `LICENSE`).
- [KZDKM/Hyprspace](https://github.com/KZDKM/Hyprspace) — GPL-2.0 Hyprspace
  workspace overview plugin; this repo only contains a build script and builds
  it from upstream source.
- Fedora packaging: `pm4rcin/Hyprland`, `celestelove/caelestia`,
  `lemmy/favorites` COPRs and `noctalia-dev/luciole`.

This repository is distributed under **GPL-3.0** (see `LICENSE`).
