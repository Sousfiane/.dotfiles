-- The TV: off unless turned on, by SUPER + T (config/bindings.lua), the hub's TV toggle or the displays panel, all
-- toggle() below. The sound goes with it (tv-audio, in local/bin).
-- On, it's left of the ASUS, in the room kept for it (config/monitors.lua). Whether it's on is kept in
-- ~/.local/state/hypr/tv ("on" or "off"), so a reload (a theme change runs one) leaves it as it was; the
-- hub's toggle reads the same file. The greeter's home has none: at the login screen the TV is off.
local M = {}

local displays = require("actions.displays")

local TV = "desc:Technical Concepts Ltd Beyond TV 0x00010000"
M.output = TV

local STATE = os.getenv("HOME") .. "/.local/state/hypr/tv"

function M.on()
	local file = io.open(STATE, "r")
	if file == nil then
		return false
	end
	local value = file:read("*l")
	file:close()
	return value == "on"
end

local function save(on)
	local file = io.open(STATE, "w")
	if file == nil then
		os.execute("mkdir -p '" .. STATE:match("(.*)/") .. "'")
		file = io.open(STATE, "w")
	end
	if file ~= nil then
		file:write(on and "on\n" or "off\n")
		file:close()
	end
end

-- the sound follows it: to the TV once its audio is up, back to what it was when it goes off (tv-audio,
-- local/bin)
local TV_AUDIO = os.getenv("HOME") .. "/.local/bin/tv-audio"

function M.toggle()
	local on = not M.on()
	save(on)
	displays.apply()
	hl.dispatch(hl.dsp.exec_cmd(on and "notify-send -a Display 'TV on'" or "notify-send -a Display 'TV off'"))
	hl.dispatch(hl.dsp.exec_cmd(on and (TV_AUDIO .. " on '" .. TV:sub(6) .. "'") or (TV_AUDIO .. " off")))
end

return M
