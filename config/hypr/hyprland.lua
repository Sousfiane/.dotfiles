-- The desktop. config/ is the settings, applied here on every load; actions/ what binds, the title bar's dots,
-- Quickshell and scripts call; lib/ what both use (the theme, leaving fullscreen).
package.path = os.getenv("HOME") .. "/.config/hypr/?.lua;" .. package.path

require("config.monitors")
require("config.autostart")
require("config.layout")
require("config.appearance")
require("config.animations")
require("config.misc")
require("config.input")
require("config.bindings")
require("config.rules")
require("config.plugins")
require("actions.wsmode") -- follows whether each workspace is tiled, floating or mixed, for the bar
require("actions.windrag") -- follows a window dragged: to the bar's workspaces, or snapped (actions/snap.lua)
require("actions.notify") -- sends Hyprland's notifications on to the desktop's
