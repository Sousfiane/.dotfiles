-- The desktop. config/ is the settings, applied here on every load; actions/ what binds, the title bar's dots,
-- Quickshell and scripts call; lib/ what both use (the theme, the state files, a screen's size, leaving fullscreen,
-- calling Quickshell, the floating terminal).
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
require("actions.windrag") -- listens for windows dragged to the bar
require("actions.notify") -- sends Hyprland's notifications on to the desktop's
