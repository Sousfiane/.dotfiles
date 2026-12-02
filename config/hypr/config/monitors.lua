-- The screens: none named here. Each is set up in Quickshell's displays panel (SUPER + O), and kept in
-- ~/.local/state/hypr/displays: how, in actions/displays.lua. The greeter uses this file too (greeter.lua).

-- before actions/displays.lua has a screen in its list (one just plugged in): its preferred mode, placed and scaled by
-- Hyprland, as in Hyprland's own default config
hl.monitor({ output = "", mode = "preferred", position = "auto", scale = "auto" })

require("actions.displays").load()
