-- The TV: off unless turned on, by SUPER + T (config/bindings.lua), the hub's TV toggle or the displays panel, all
-- toggle() below. The sound goes with it (tv-audio, in local/bin).
-- On, it's left of the ASUS, in the room kept for it (config/monitors.lua). Whether it's on is kept in
-- ~/.local/state/hypr/tv ("on" or "off"), so a reload (a theme change runs one) leaves it as it was; the
-- hub's toggle reads the same file. The greeter's home has none: at the login screen the TV is off.
local M = {}

local displays = require("actions.displays")
local state = require("lib.state")

-- there from the start: Quickshell follows it, and can't follow a file that doesn't exist
if os.getenv("QS_GREETER_HOME") == nil and state.read("tv") == nil then
	state.write("tv", "off\n")
end

local TV = "desc:Technical Concepts Ltd Beyond TV 0x00010000"
M.output = TV

function M.on()
	return state.line("tv") == "on"
end

-- the sound follows it: to the TV once its audio is up, back to what it was when it goes off (tv-audio,
-- local/bin)
local TV_AUDIO = os.getenv("HOME") .. "/.local/bin/tv-audio"

function M.toggle()
	local on = not M.on()
	state.write("tv", on and "on\n" or "off\n")
	displays.apply()
	hl.exec_cmd("notify-send -a Display 'TV " .. (on and "on" or "off") .. "'")
	hl.exec_cmd(TV_AUDIO .. (on and " on '" .. TV:sub(6) .. "'" or " off"))
end

return M
