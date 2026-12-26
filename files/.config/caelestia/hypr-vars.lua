-- Personal Caelestia variables, merged over ~/.config/hypr/variables.lua.
-- Kept in ~/.config/caelestia/ so dotfile updates never overwrite it.
-- Values mirror the niri setup where it makes sense (apps, cursor, touchpad,
-- gaps/rounding/border, opacity).

return {
    -- Apps (mirrors niri binds: ghostty / zed / luciole)
    terminal     = "ghostty",
    browser      = "firefox",
    editor       = "zed",
    fileExplorer = "luciole",

    -- Cursor (same as niri local.kdl; theme lives in ~/.icons/VivianBLZ)
    cursorTheme  = "VivianBLZ",
    cursorSize   = 24,

    -- Audio: allow raising output volume up to 150% (matches Caelestia maxVolume)
    volumeMax = 150,

    -- Touchpad (niri: tap, dwt, natural-scroll, accel-speed 0.0, default scroll factor)
    touchpadDisableTyping = true,
    touchpadScrollFactor  = 1.0,

    -- Layout geometry: small gaps, kept concentric with Caelestia's outer border
    -- (border rounding 25 = gaps_out 3 + window rounding 22).
    -- Hyprland 0.57 uses per-window CSS gaps: between two windows the visible gap
    -- is 2 * windowGapsIn, while the gap to the Caelestia border is windowGapsOut.
    workspaceGaps       = 4,
    windowGapsIn        = 2,  -- -> 4px between windows
    windowGapsOut       = 4,  -- -> 4px between window and Caelestia border
    singleWindowGapsOut = 4,
    windowRounding      = 21, -- 25 (Caelestia border rounding) - 4 gap
    windowRoundingPower = 2,

    -- Window border width only; colours follow the Caelestia scheme dynamically
    -- (active = scheme.primary e6, inactive = scheme.onSurfaceVariant 11).
    windowBorderSize = 2,

    -- No window shadow/glow (Caelestia's default shadow is a light inversePrimary
    -- haze that shows up as a glow around borders on the dark wallpaper).
    shadowEnabled = false,

    -- niri has no swipe-to-suspend gesture; keep Caelestia's touchpad gestures
    -- (workspace swipe / special workspace) but disable the suspend gesture.
    sleepGestureCmd = "true",
}
