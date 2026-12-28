-- ~/.config/caelestia/hypr-user.lua
-- Loaded at the very end of ~/.config/hypr/hyprland.lua.
--
-- Goal: Hyprland + Caelestia behaves like the existing niri setup:
--   * scrolling columns (Hyprland 0.57's built-in "scrolling" layout)
--   * the same keybinds as ~/.config/niri/binds.kdl (+ local.kdl / config.kdl)
--   * the same startup apps (vicinae, fcitx5, gamescope, touchscreen gestures)
-- Caelestia's own default keymap is removed below and replaced with this one.

local home = os.getenv("HOME")

----------------------------------------------------------------------
-- Environment (mirrors niri environment {} block)
----------------------------------------------------------------------
hl.env("GTK_IM_MODULE", "fcitx")
hl.env("QT_IM_MODULE", "fcitx")
hl.env("XMODIFIERS", "@im=fcitx")
hl.env("SDL_IM_MODULE", "fcitx")
hl.env("GLFW_IM_MODULE", "ibus")

-- Keep Qt apps on the same platform theme as in niri (unset/empty), instead of
-- Caelestia's default qtengine theme takeover.
hl.env("QT_QPA_PLATFORMTHEME", "")

----------------------------------------------------------------------
-- Layout: standard Hyprland dwindle tiling
----------------------------------------------------------------------
hl.config({
    general = {
        layout = "dwindle",
    },
    binds = {
        -- Directional window focus/move must stay inside its monitor.
        window_direction_monitor_fallback = false,
    },
})

----------------------------------------------------------------------
-- Animations: snappy, matched to the niri/Noctalia feel
----------------------------------------------------------------------
-- Hyprland speed is in 100ms units (duration_ms = 100 * speed):
-- niri window-open/close = 150ms -> speed 1.5
hl.curve("niriEaseOutExpo", { type = "bezier", points = { { 0.16, 1 }, { 0.3, 1 } } })
hl.curve("niriEaseOutQuad", { type = "bezier", points = { { 0.5, 1 }, { 0.89, 1 } } })

-- niri springs converted to mass=1 (damping = 2 * ratio * sqrt(stiffness))
hl.curve("niriWindowMove", { type = "spring", mass = 1, stiffness = 323, damping = 26.958 })
hl.curve("niriView", { type = "spring", mass = 1, stiffness = 423, damping = 34.964 })
hl.curve("niriWorkspace", { type = "spring", mass = 1, stiffness = 523, damping = 36.591 })

hl.animation({ leaf = "windowsIn", enabled = true, speed = 1.5, bezier = "niriEaseOutExpo" })
hl.animation({ leaf = "windowsOut", enabled = true, speed = 1.5, bezier = "niriEaseOutQuad" })
hl.animation({ leaf = "windowsMove", enabled = true, speed = 1, spring = "niriWindowMove" })
hl.animation({ leaf = "workspaces", enabled = true, speed = 1, spring = "niriWorkspace" })
hl.animation({ leaf = "specialWorkspace", enabled = true, speed = 1.5, bezier = "niriEaseOutExpo", style = "slidefadevert 15%" })
hl.animation({ leaf = "layersIn", enabled = true, speed = 1.5, bezier = "niriEaseOutExpo", style = "slide" })
hl.animation({ leaf = "layersOut", enabled = true, speed = 1.5, bezier = "niriEaseOutQuad", style = "slide" })
hl.animation({ leaf = "fadeLayers", enabled = true, speed = 1.5, bezier = "niriEaseOutQuad" })
hl.animation({ leaf = "fade", enabled = true, speed = 1.5, bezier = "niriEaseOutQuad" })
hl.animation({ leaf = "fadeDim", enabled = true, speed = 1.5, bezier = "niriEaseOutQuad" })
hl.animation({ leaf = "border", enabled = true, speed = 1.5, bezier = "niriEaseOutQuad" })

----------------------------------------------------------------------
-- Input (mirrors niri input / keyboard settings)
----------------------------------------------------------------------
hl.config({
    input = {
        kb_layout          = "us",
        kb_options         = "caps:escape_shifted_capslock",
        numlock_by_default = true,
        sensitivity        = 0.0,
    },
})

----------------------------------------------------------------------
-- Monitors (mirrors niri local.kdl)
----------------------------------------------------------------------
-- Persistent per-monitor rules live in ~/.config/caelestia/hypr-monitors.lua,
-- matched by EDID description so they survive port changes and reconnects.
-- Edit them with Nexus -> Displays or `hypr-monitors` (see README).
local monitors_path = home .. "/.config/caelestia/hypr-monitors.lua"
local monitors_file = io.open(monitors_path, "r")
if monitors_file then
    monitors_file:close()
    local ok, monitors = pcall(dofile, monitors_path)
    if ok and type(monitors) == "table" then
        for _, monitor in ipairs(monitors) do
            hl.monitor(monitor)
        end
    end
end

----------------------------------------------------------------------
-- Window rules (from niri config.kdl)
----------------------------------------------------------------------
local float_apps = {
    "gnome-calculator",
    "galculator",
    "blueman-manager",
    "xdg-desktop-portal",
    "moca-control",
    "zoom",
}
for _, cls in ipairs(float_apps) do
    hl.window_rule({ match = { class = cls }, float = true, center = true })
end

----------------------------------------------------------------------
-- Startup apps (mirrors niri spawn-at-startup + graphical session)
----------------------------------------------------------------------
-- Started by systemd/xdg autostart via the uwsm-managed session:
--   noctalia.service  -> moved to niri.service only (never starts here)
--   moca-control.service, warp-desktop-svc.service, ghostty single-instance
--   XDG autostart: net.blip.Blip, net.mercen.migu, remmina-applet, ...
-- Caelestia itself starts its shell, cliphist watchers, etc. in hypr/execs.lua.
hl.on("hyprland.start", function()
    hl.exec_cmd("vicinae server")
    hl.exec_cmd("fcitx5 -d --replace")
    hl.exec_cmd("gamescope")
    hl.exec_cmd(home .. "/.config/caelestia/hypr-gestures.sh")
    hl.exec_cmd("systemctl --user start --no-block hyprpolkitagent.service")
end)

----------------------------------------------------------------------
-- Keybinds
----------------------------------------------------------------------
-- Drop Caelestia's default keymap so nothing shadows the niri keybinds.
hl.unbind("all")

local locked           = { locked = true }
local repeating        = { repeating = true }
local locked_repeating = { locked = true, repeating = true }
local mouse            = { mouse = true }

-- Helpers -----------------------------------------------------------------

local function shot_region()
    return hl.dsp.exec_cmd("caelestia screenshot -r")
end

local function shot_fullscreen()
    return hl.dsp.exec_cmd("caelestia screenshot")
end

local function shot_annotate()
    return hl.dsp.exec_cmd("caelestia screenshot -r -f")
end

local function shot_all()
    return hl.dsp.exec_cmd(home .. "/Scripts/caelestia-screenshot-all.sh")
end

-- niri "next-window filter=app-id" / "previous-window filter=app-id"
local function cycle_same_app(forward)
    return function()
        local aw = hl.get_active_window()
        if not aw then
            return
        end
        local wins = hl.get_windows({ class = aw.class })
        if #wins < 2 then
            return
        end
        local idx = 1
        for i, w in ipairs(wins) do
            if w.address == aw.address then
                idx = i
                break
            end
        end
        local target = wins[((idx - 1 + (forward and 1 or -1)) % #wins) + 1]
        if target then
            hl.dispatch(hl.dsp.focus({ window = "address:" .. target.address }))
        end
    end
end

-- Workspace ranges: the main monitor (at layout origin x=0) owns 1-5, the
-- secondary monitor owns 6-10. Dynamic: empty workspaces still disappear, and
-- nothing can be created beyond workspace 10.
local function monitor_workspace_range(monitor)
    if not monitor then
        return nil, nil
    end
    local monitors = hl.get_monitors()
    -- With only one connected display, combine both ranges (1-10) on it.
    if #monitors <= 1 then
        return 1, 10
    end
    if (monitor.x or 0) == 0 then
        return 1, 5
    end
    return 6, 10
end

-- Bind workspace IDs to their monitor so focusing/creating/moving never
-- lands on the wrong monitor. Re-run on layout changes so ranges follow the
-- main display even if monitor IDs are reassigned.
local function register_workspace_ranges()
    local monitors = hl.get_monitors()
    for _, mon in ipairs(monitors) do
        local min_id, max_id = monitor_workspace_range(mon)
        if min_id then
            for id = min_id, max_id do
                hl.workspace_rule({ workspace = tostring(id), monitor = mon.name })
            end
        end
    end

    -- Keep existing workspaces on the monitor that owns their range (e.g.
    -- move 6-10 to the secondary when it is reconnected, or keep them on the
    -- main monitor when it is the only display).
    for _, ws in ipairs(hl.get_workspaces()) do
        if not ws.special and ws.id and ws.monitor then
            for _, mon in ipairs(monitors) do
                local min_id, max_id = monitor_workspace_range(mon)
                if min_id and ws.id >= min_id and ws.id <= max_id then
                    if mon.id ~= ws.monitor.id then
                        hl.dispatch(hl.dsp.workspace.move({ workspace = ws.id, monitor = mon.name }))
                    end
                    break
                end
            end
        end
    end
end
register_workspace_ranges()
hl.on("monitor.added", register_workspace_ranges)
hl.on("monitor.removed", register_workspace_ranges)
hl.on("monitor.layout_changed", register_workspace_ranges)

-- Workspace digits: Alt+1..9 -> workspace 1..9, Alt+0 -> workspace 10.
-- 1-5 live on the main monitor, 6-10 on the secondary monitor.
for i = 1, 10 do
    local key = i % 10 -- 10 maps to key 0
    hl.bind("ALT + " .. key, hl.dsp.focus({ workspace = i }))
    hl.bind("ALT + SHIFT + " .. key, hl.dsp.window.move({ workspace = i }))
end

-- Vim-style directional focus/move between windows (J/K = down/up) ---------
hl.bind("ALT + J", hl.dsp.focus({ direction = "down" }), repeating)
hl.bind("ALT + K", hl.dsp.focus({ direction = "up" }), repeating)
hl.bind("ALT + SHIFT + J", hl.dsp.window.move({ direction = "down" }), repeating)
hl.bind("ALT + SHIFT + K", hl.dsp.window.move({ direction = "up" }), repeating)

-- Workspaces: cycle existing workspaces within this monitor's range, plus ONE
-- empty workspace after the last used one (never beyond the range maximum).
function cycle_workspace_target(direction)
    local active = hl.get_active_workspace()
    if not active then
        return nil
    end

    local current = active.id or 1
    local min_id, max_id = monitor_workspace_range(active.monitor)
    if not min_id then
        return current
    end

    local ids = {}
    local max_used = nil
    for _, ws in ipairs(hl.get_workspaces()) do
        if not ws.special and ws.id and ws.id >= min_id and ws.id <= max_id then
            if not active.monitor or not ws.monitor or ws.monitor == active.monitor then
                ids[#ids + 1] = ws.id
                if (ws.windows or 0) > 0 and (not max_used or ws.id > max_used) then
                    max_used = ws.id
                end
            end
        end
    end
    table.sort(ids)
    if #ids == 0 then
        return current
    end

    if direction > 0 then
        for _, id in ipairs(ids) do
            if id > current then
                return id
            end
        end
        if max_used and current == max_used and max_used < max_id then
            return max_used + 1
        end
        return current
    else
        for i = #ids, 1, -1 do
            if ids[i] < current then
                return ids[i]
            end
        end
        return math.max(current, min_id)
    end
end

function cycle_workspace(direction)
    local active = hl.get_active_workspace()
    if not active then
        return
    end
    local current = active.id or 1
    local target = cycle_workspace_target(direction)
    if target and target ~= current then
        hl.dispatch(hl.dsp.focus({ workspace = target }))
    end
end

function move_window_workspace(direction)
    local active = hl.get_active_workspace()
    if not active then
        return
    end
    local current = active.id or 1
    local min_id, max_id = monitor_workspace_range(active.monitor)
    if not min_id then
        return
    end
    -- Step to the adjacent workspace slot, including empty slots, instead of
    -- jumping to the next existing workspace.
    local target = current + (direction > 0 and 1 or -1)
    if target < min_id or target > max_id then
        return
    end
    if hl.get_active_window() then
        hl.dispatch(hl.dsp.window.move({ workspace = target }))
    end
end

-- Keep the range maximum available as the trailing empty workspace after a
-- window moves into it: if the top workspace occupies the range maximum and
-- lower slots are free, shift the top contiguous run down by one.
local function compact_workspace_ids()
    for _, mon in ipairs(hl.get_monitors()) do
        local min_id, max_id = monitor_workspace_range(mon)
        if min_id then
            local ws_list = {}
            local by_id = {}
            local has_empty = false
            for _, ws in ipairs(hl.get_workspaces()) do
                if not ws.special and ws.id and ws.id >= min_id and ws.id <= max_id and ws.monitor and ws.monitor.id == mon.id then
                    by_id[ws.id] = true
                    ws_list[#ws_list + 1] = { id = ws.id, windows = ws.windows or 0 }
                    if (ws.windows or 0) == 0 then
                        has_empty = true
                    end
                end
            end
            table.sort(ws_list, function(a, b) return a.id < b.id end)
            local highest = ws_list[#ws_list]
            if highest and highest.id == max_id and highest.windows > 0 and not has_empty then
                local gap = nil
                for id = max_id - 1, min_id, -1 do
                    if not by_id[id] then
                        gap = id
                        break
                    end
                end
                if gap then
                    for _, entry in ipairs(ws_list) do
                        if entry.id > gap then
                            local target = entry.id - 1
                            if not by_id[target] then
                                hl.dispatch(hl.dsp.workspace.change_id({ workspace = entry.id, id = target }))
                                by_id[entry.id] = nil
                                by_id[target] = true
                            end
                        end
                    end
                end
            end
        end
    end
end

hl.on("workspace.created", compact_workspace_ids)
hl.on("workspace.removed", compact_workspace_ids)
hl.on("window.move_to_workspace", compact_workspace_ids)
hl.on("workspace.move_to_monitor", compact_workspace_ids)
compact_workspace_ids()

-- Alt+Shift+H/L: move the active window left/right inside the workspace; at
-- the monitor's left/right edge, move it to the previous/next workspace of the
-- same monitor instead of jumping to another monitor.
function move_window_direction(direction)
    local win = hl.get_active_window()
    local mon = hl.get_active_monitor()
    if not win or not mon then
        return
    end

    local scale = (mon.scale and mon.scale > 0) and mon.scale or 1
    local mon_left = mon.x
    local mon_right = mon.x + mon.width / scale
    local wx1 = win.at.x
    local wx2 = wx1 + win.size.x

    if direction == "right" then
        if wx2 >= mon_right - 24 then
            move_window_workspace(1)
        else
            hl.dispatch(hl.dsp.window.move({ direction = "right" }))
        end
    elseif direction == "left" then
        if wx1 <= mon_left + 80 then
            move_window_workspace(-1)
        else
            hl.dispatch(hl.dsp.window.move({ direction = "left" }))
        end
    else
        hl.dispatch(hl.dsp.window.move({ direction = direction }))
    end
end

hl.bind("ALT + CTRL + H", function() cycle_workspace(-1) end, repeating)
hl.bind("ALT + CTRL + L", function() cycle_workspace(1) end, repeating)
hl.bind("ALT + SHIFT + CTRL + H", function() move_window_workspace(-1) end, repeating)
hl.bind("ALT + SHIFT + CTRL + L", function() move_window_workspace(1) end, repeating)

-- Dwindle helpers --------------------------------------------------------
local function resize_active(px, py)
    return function()
        local win = hl.get_active_window()
        if win and win.size then
            local w = math.floor(win.size.x * (px / 100))
            local h = math.floor(win.size.y * (py / 100))
            hl.dispatch(hl.dsp.window.resize({ x = w, y = h, relative = true }))
        end
    end
end

local width_presets = { 0.33333, 0.5, 0.66667 }
local function cycle_width_preset()
    return function()
        local win = hl.get_active_window()
        local mon = hl.get_active_monitor()
        if not (win and win.size and mon and mon.mode and mon.mode.width) then
            return
        end
        local cur = win.size.x / mon.mode.width
        local target = width_presets[1]
        for _, p in ipairs(width_presets) do
            if p > cur + 0.02 then
                target = p
                break
            end
        end
        local delta = math.floor(mon.mode.width * target) - win.size.x
        if delta ~= 0 then
            hl.dispatch(hl.dsp.window.resize({ x = delta, y = 0, relative = true }))
        end
    end
end

-- Focus / move / widths (dwindle equivalents of niri column actions) ------
hl.bind("ALT + H", hl.dsp.focus({ direction = "left" }))
hl.bind("ALT + L", hl.dsp.focus({ direction = "right" }))
hl.bind("ALT + SHIFT + H", function() move_window_direction("left") end)
hl.bind("ALT + SHIFT + L", function() move_window_direction("right") end)
hl.bind("SUPER + mouse_down", hl.dsp.focus({ direction = "right" }))
hl.bind("SUPER + mouse_up", hl.dsp.focus({ direction = "left" }))

hl.bind("SUPER + BracketLeft", hl.dsp.window.move({ into_or_create_group = "left" }))
hl.bind("SUPER + BracketRight", hl.dsp.window.move({ into_or_create_group = "right" }))
hl.bind("SUPER + Period", hl.dsp.window.move({ out_of_group = true }))

hl.bind("SUPER + R", cycle_width_preset())
hl.bind("ALT + O", resize_active(10, 0), repeating)
hl.bind("ALT + Y", resize_active(-10, 0), repeating)
hl.bind("ALT + I", resize_active(0, 10), repeating)
hl.bind("ALT + U", resize_active(0, -10), repeating)
hl.bind("ALT + A", hl.dsp.window.fullscreen({ mode = "maximized" }))
hl.bind("SUPER + CTRL + F", hl.dsp.window.fullscreen({ mode = "maximized" }))
hl.bind("ALT + C", hl.dsp.window.center())

-- Window actions ----------------------------------------------------------
hl.bind("ALT + F", hl.dsp.window.fullscreen({ mode = "fullscreen" }))
hl.bind("ALT + T", hl.dsp.window.float())
hl.bind("ALT + SHIFT + Q", hl.dsp.window.close())
hl.bind("SUPER + SHIFT + K", hl.dsp.window.move({ direction = "up" }), repeating)
hl.bind("SUPER + SHIFT + Up", hl.dsp.window.move({ direction = "up" }), repeating)
hl.bind("SUPER + W", hl.dsp.group.toggle()) -- toggle-column-tabbed-display (closest: group tabs)

hl.bind("SUPER + mouse:272", hl.dsp.window.drag(), mouse)
hl.bind("SUPER + mouse:273", hl.dsp.window.resize(), mouse)

-- Alt+Tab / Alt+Shift+Tab / Alt+grave / Alt+Shift+grave (recent windows) --
hl.bind("ALT + Tab", hl.dsp.window.cycle_next(), repeating)
hl.bind("SHIFT + ALT + Tab", hl.dsp.window.cycle_next({ next = false }), repeating)
hl.bind("ALT + grave", cycle_same_app(true), repeating)
hl.bind("ALT + SHIFT + grave", cycle_same_app(false), repeating)

-- Monitor focus / move ----------------------------------------------------
-- Pick neighbour monitors from their layout geometry instead of relying on
-- Hyprland's directional lookup, which fails if there is a gap between outputs.
function monitor_center(m)
    local scale = (m.scale and m.scale > 0) and m.scale or 1
    return m.x + (m.width / scale) / 2, m.y + (m.height / scale) / 2
end

function neighbor_monitor(direction)
    local active = hl.get_active_monitor()
    if not active then
        return nil
    end
    local ax, ay = monitor_center(active)
    local best, best_score = nil, nil
    for _, m in ipairs(hl.get_monitors()) do
        if m.name ~= active.name and m.enabled ~= false then
            local mx, my = monitor_center(m)
            local dx, dy = mx - ax, my - ay
            local primary, secondary
            if direction == "l" then
                primary, secondary = -dx, math.abs(dy)
            elseif direction == "r" then
                primary, secondary = dx, math.abs(dy)
            elseif direction == "u" then
                primary, secondary = -dy, math.abs(dx)
            else
                primary, secondary = dy, math.abs(dx)
            end
            if primary > 0 then
                local score = primary + secondary * 2
                if not best_score or score < best_score then
                    best, best_score = m, score
                end
            end
        end
    end
    return best
end

function focus_monitor(direction)
    return function()
        local target = neighbor_monitor(direction)
        if target then
            hl.dispatch(hl.dsp.focus({ monitor = target.name }))
        end
    end
end

function move_window_to_monitor(direction)
    return function()
        local target = neighbor_monitor(direction)
        if target then
            hl.dispatch(hl.dsp.window.move({ monitor = target.name }))
        end
    end
end

hl.bind("ALT + Comma", focus_monitor("u"))
hl.bind("ALT + M", focus_monitor("d"))
hl.bind("ALT + N", focus_monitor("l"))
hl.bind("ALT + Period", focus_monitor("r"))

hl.bind("ALT + SHIFT + Comma", move_window_to_monitor("u"))
hl.bind("ALT + SHIFT + M", move_window_to_monitor("d"))
hl.bind("ALT + SHIFT + N", move_window_to_monitor("l"))
hl.bind("ALT + SHIFT + Period", move_window_to_monitor("r"))

hl.bind("SUPER + CTRL + H", focus_monitor("l"))
hl.bind("SUPER + CTRL + L", focus_monitor("r"))
hl.bind("SUPER + CTRL + Left", focus_monitor("l"))
hl.bind("SUPER + CTRL + Right", focus_monitor("r"))

hl.bind("SUPER + SHIFT + CTRL + H", move_window_to_monitor("l"))
hl.bind("SUPER + SHIFT + CTRL + L", move_window_to_monitor("r"))
hl.bind("SUPER + SHIFT + CTRL + Left", move_window_to_monitor("l"))
hl.bind("SUPER + SHIFT + CTRL + Right", move_window_to_monitor("r"))

-- Hyprspace workspace overview plugin (KZDKM/Hyprspace)
hl.plugin.load(home .. "/.local/share/hyprspace/Hyprspace.so")
hl.config({
    plugin = {
        overview = {
            -- 75% of the default 250px top overview panel height.
            panelHeight = 188,
            -- Show one trailing empty workspace (range-aware plugin patch,
            -- max 5/10) but no in-between placeholder workspaces.
            showNewWorkspace = 1,
            showEmptyWorkspace = 0,
        },
    },
})
hl.bind("ALT + G", function()
    hl.plugin.overview.toggle()
end, { description = "Toggle Hyprspace overview" })

-- Caelestia shell actions (mirrors Noctalia commands from niri) ----------
hl.bind("SUPER + Space", hl.dsp.global("caelestia:launcher"))
hl.bind("SUPER + Comma", hl.dsp.global("caelestia:nexus"))
hl.bind("SUPER + X", hl.dsp.global("caelestia:session"))
hl.bind("SUPER + L", hl.dsp.global("caelestia:lock"))
hl.bind("SUPER + ALT + V", hl.dsp.exec_cmd("caelestia clipboard"))
hl.bind("ALT + Space", hl.dsp.exec_cmd("vicinae toggle"))

-- Noctalia plugin equivalents / app shortcuts -----------------------------
hl.bind("SUPER + SHIFT + R", hl.dsp.exec_cmd("hyprpicker -a")) -- color picker
hl.bind("SUPER + ALT + M", hl.dsp.exec_cmd("wpctl set-mute @DEFAULT_AUDIO_SOURCE@ toggle"))
hl.bind("SUPER + T", hl.dsp.exec_cmd("ghostty"))
hl.bind("SUPER + B", hl.dsp.exec_cmd(home .. "/Scripts/helium-webgpu-fallback.sh"))
hl.bind("SUPER + C", hl.dsp.exec_cmd("zed"))
hl.bind("SUPER + E", hl.dsp.exec_cmd("luciole"))
hl.bind("SUPER + V", hl.dsp.exec_cmd(home .. "/.local/share/sunbird/sunbird --no-runtime"))
hl.bind("SUPER + SHIFT + X", hl.dsp.exec_cmd(home .. "/Scripts/ocr-snap.sh"))
hl.bind("SUPER + SHIFT + C", hl.dsp.exec_cmd(home .. "/Scripts/caelestia-toggle-theme.sh"))
hl.bind("SUPER + ALT + CTRL + W", hl.dsp.exec_cmd(home .. "/Scripts/caelestia-wallpaper-picker.sh"))

hl.bind("SUPER + M", hl.dsp.exec_cmd("sh -c 'pgrep -x warpmod >/dev/null || exec warpmod --normal'"))
hl.bind("SUPER + SHIFT + M", hl.dsp.exec_cmd("sh -c 'pgrep -x warpd >/dev/null || exec warpd --hint'"))

-- Screenshots (same key layout as niri, mapped to Caelestia actions) ------
hl.bind("Print", shot_region(), locked)
hl.bind("CTRL + Print", shot_fullscreen(), locked)
hl.bind("ALT + Print", shot_annotate(), locked)
hl.bind("SUPER + Print", shot_all(), locked)

hl.bind("SHIFT + Insert", shot_region(), locked)
hl.bind("CTRL + SHIFT + Insert", shot_fullscreen(), locked)
hl.bind("ALT + SHIFT + Insert", shot_annotate(), locked)
hl.bind("SUPER + SHIFT + Insert", shot_all(), locked)

hl.bind("SUPER + SHIFT + S", shot_region(), locked)

hl.bind("XF86Launch1", shot_region(), locked)
hl.bind("CTRL + XF86Launch1", shot_fullscreen(), locked)
hl.bind("ALT + XF86Launch1", shot_annotate(), locked)
hl.bind("SUPER + XF86Launch1", shot_all(), locked)

-- Audio / brightness / media keys -----------------------------------------
hl.bind("XF86AudioRaiseVolume", hl.dsp.exec_cmd("wpctl set-mute @DEFAULT_AUDIO_SINK@ 0; wpctl set-volume -l 1.5 @DEFAULT_AUDIO_SINK@ 10%+"), locked_repeating)
hl.bind("XF86AudioLowerVolume", hl.dsp.exec_cmd("wpctl set-mute @DEFAULT_AUDIO_SINK@ 0; wpctl set-volume @DEFAULT_AUDIO_SINK@ 10%-"), locked_repeating)
hl.bind("XF86AudioMute", hl.dsp.exec_cmd("wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle"), locked)
hl.bind("XF86AudioMicMute", hl.dsp.exec_cmd("wpctl set-mute @DEFAULT_AUDIO_SOURCE@ toggle"), locked)
hl.bind("CTRL + XF86AudioLowerVolume", hl.dsp.exec_cmd("playerctl position 3-"), locked)
hl.bind("CTRL + XF86AudioRaiseVolume", hl.dsp.exec_cmd("playerctl position 3+"), locked)

hl.bind("XF86MonBrightnessUp", hl.dsp.global("caelestia:brightnessUp"), locked)
hl.bind("XF86MonBrightnessDown", hl.dsp.global("caelestia:brightnessDown"), locked)

hl.bind("XF86AudioPlay", hl.dsp.global("caelestia:mediaToggle"), locked)
hl.bind("XF86AudioPause", hl.dsp.global("caelestia:mediaToggle"), locked)
hl.bind("XF86AudioNext", hl.dsp.global("caelestia:mediaNext"), locked)
hl.bind("XF86AudioPrev", hl.dsp.global("caelestia:mediaPrev"), locked)

hl.bind("XF86KbdBrightnessDown", hl.dsp.exec_cmd("brightnessctl -d asus::kbd_backlight set 1-"))
hl.bind("XF86KbdBrightnessUp", hl.dsp.exec_cmd("brightnessctl -d asus::kbd_backlight set +1"))

----------------------------------------------------------------------
-- Not mapped (niri-only actions with no Hyprland equivalent):
--   Alt+G               toggle-overview            (mapped to caelestia:showall above)
--   SUPER+Shift+Page_Up move-workspace-up          (Hyprland workspaces are numeric)
--   SUPER+Home          focus-column-first         (dwindle has no column order)
--   SUPER+CTRL+C        center-visible-columns     (dwindle has no columns)
--   SUPER+CTRL+R        reset-window-height        (no saved height preset)
--   SUPER+Shift+V       switch-focus floating/tiling
--   SUPER+Escape        toggle keyboard shortcuts inhibit
--   SUPER+Shift+Slash   Noctalia keybind cheatsheet
--   SUPER+Shift+Q       Noctalia QR scanner plugin
----------------------------------------------------------------------
