-- The login screen's compositor: greetd runs this Hyprland as the `greeter` user (/etc/greetd/config.toml,
-- written by install/steps/greeter.sh), with the desktop's own screens, as set up in the displays panel and read
-- from the user's home (config/monitors.lua), its keyboard (config/input.lua) and the Quickshell greeter
-- (~/.config/quickshell/greeter.qml). Once the greeter has handed the session to greetd it quits, and this Hyprland
-- exits with it, so greetd can start the session.
--
-- $HOME here is the greeter's: the user's home is QS_GREETER_HOME, which greetd's config sets.

local home = os.getenv("QS_GREETER_HOME") or os.getenv("HOME")
package.path = home .. "/.config/hypr/?.lua;" .. package.path

require("config.monitors")
require("config.input")

hl.config({
	misc = {
		force_default_wallpaper = 0,
		disable_hyprland_logo = true,
	},

	animations = {
		enabled = false,
	},
})

-- who logs in: greetd's config says, or it's who the home is named after (a config.toml from before it said)
local user = os.getenv("QS_GREETER_USER") or home:match("[^/]+$")

-- The greeter, and this Hyprland exits with it, however it ended: greetd starts the session once someone logged
-- in, or the greeter again. If it won't come up, CTRL + ALT + F2 gives a text console. It gets QS_GREETER_HOME
-- from greetd through this Hyprland (and falls back to $HOME as above); only the user may be this file's guess.
hl.on("hyprland.start", function()
	local greeter = home .. "/.config/quickshell/greeter.qml"
	hl.exec_cmd(("QS_GREETER_USER='%s' qs -p '%s'; hyprctl dispatch 'hl.dsp.exit()'"):format(user, greeter))
end)
