-- The keyboard's and mouse's settings: what config/input.lua sets, with what the hub's Mouse & Keyboard page changed on
-- top (Quickshell's services/hardware/InputPrefs.qml). The changes are kept in ~/.local/state/hypr/input, one a line
-- (key=value), so a reload leaves them; "default" takes one back. The greeter's home has no such file: the login
-- screen is always plain config/input.lua.
local M = {}

local state = require("lib.state")

-- what can be changed, and how it's read back from the file
local KEYS = {
	sensitivity = tonumber,
	accel_profile = tostring,
	natural_scroll = function(v)
		return v == "true"
	end,
	scroll_factor = tonumber,
	repeat_rate = tonumber,
	repeat_delay = tonumber,
	kb_layout = tostring,
}

local function read()
	local saved = {}
	local file = io.open(state.DIR .. "input", "r")
	if file ~= nil then
		for line in file:lines() do
			local key, value = line:match("^([%l_]+)=(.+)$")
			if key ~= nil and KEYS[key] ~= nil then
				saved[key] = KEYS[key](value)
			end
		end
		file:close()
	end
	return saved
end

local defaults = {}

-- config/input.lua's own, then the changes
function M.apply(base)
	defaults = base
	local all = {}
	for key, value in pairs(base) do
		all[key] = value
	end
	for key, value in pairs(read()) do
		all[key] = value
	end
	hl.config({ input = all })
end

function M.set(key, value)
	if KEYS[key] == nil then
		return
	end
	local saved = read()
	saved[key] = value
	if value == "default" or value == defaults[key] then
		saved[key] = nil
	end
	local file = state.writer("input")
	if file ~= nil then
		for k, v in pairs(saved) do
			file:write(k, "=", tostring(v), "\n")
		end
		file:close()
	end
	-- one back to its default needs Hyprland's own, which a reload gives
	if value == "default" and defaults[key] == nil then
		hl.exec_cmd("hyprctl reload")
	else
		M.apply(defaults)
	end
end

return M
