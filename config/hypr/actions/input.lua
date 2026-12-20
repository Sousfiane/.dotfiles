-- The keyboard's, mouse's and touchpad's settings: what config/input.lua sets, with what the hub's Mouse & Keyboard page
-- changed on top (Quickshell's services/hardware/InputPrefs.qml). The changes are kept in ~/.local/state/hypr/input, one
-- a line (key=value, the touchpad's as touchpad_key), so a reload leaves them; "default" takes one back. The greeter's
-- home has no such file: the login screen is always plain config/input.lua.
local M = {}

local state = require("lib.state")

local function yes(v)
	return v == "true"
end

-- what can be changed, and how it's read back from the file
local KEYS = {
	sensitivity = tonumber,
	accel_profile = tostring,
	natural_scroll = yes,
	scroll_factor = tonumber,
	touchpad_sensitivity = tonumber,
	touchpad_accel_profile = tostring,
	touchpad_natural_scroll = yes,
	touchpad_scroll_factor = tonumber,
	repeat_rate = tonumber,
	repeat_delay = tonumber,
	kb_layout = tostring,
}

-- the touchpad's that Hyprland only has for a device by name: its input.touchpad has no such options
local BY_DEVICE = { sensitivity = true, accel_profile = true }

local function read()
	local saved = {}
	for line in (state.read("input") or ""):gmatch("[^\n]+") do
		local key, value = line:match("^([%l_]+)=(.+)$")
		if key ~= nil and KEYS[key] ~= nil then
			saved[key] = KEYS[key](value)
		end
	end
	return saved
end

-- the touchpads, named as Hyprland names them. From the kernel: Hyprland has no devices yet when it first reads its
-- config, and doesn't say which are touchpads.
function M.touchpads()
	local names = {}
	local file = io.open("/proc/bus/input/devices", "r")
	if file == nil then
		return names
	end
	for line in file:lines() do
		local name = (line:match('^N: Name="(.*)"') or ""):lower()
		if name:find("touchpad") or name:find("trackpad") then
			names[#names + 1] = name:gsub(" ", "-")
		end
	end
	file:close()
	return names
end

local base = {} -- config/input.lua's own, as given
local defaults = {} -- the same by key, as KEYS names them
local used = {} -- with the changes

-- config/input.lua's own, then the changes
function M.apply(own)
	base, defaults, used = own, {}, {}
	for key, value in pairs(base) do
		if key ~= "touchpad" then
			defaults[key] = value
		end
	end
	for key, value in pairs(base.touchpad or {}) do
		defaults["touchpad_" .. key] = value
	end
	for key, value in pairs(defaults) do
		used[key] = value
	end
	for key, value in pairs(read()) do
		used[key] = value
	end

	local input, touchpad, device = {}, {}, {}
	for key, value in pairs(used) do
		local name = key:match("^touchpad_(.+)$")
		if name == nil then
			input[key] = value
		elseif BY_DEVICE[name] then
			device[name] = value
		else
			touchpad[name] = value
		end
	end
	input.touchpad = touchpad
	hl.config({ input = input })
	for _, name in ipairs(M.touchpads()) do
		local spec = { name = name }
		for key, value in pairs(device) do
			spec[key] = value
		end
		hl.device(spec)
	end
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
	local lines = {}
	for k, v in pairs(saved) do
		lines[#lines + 1] = k .. "=" .. tostring(v) .. "\n"
	end
	state.write("input", table.concat(lines))
	-- one back to its default needs Hyprland's own, which a reload gives
	if value == "default" and defaults[key] == nil then
		hl.exec_cmd("hyprctl reload")
	else
		M.apply(base)
	end
end

-- what's in use, for the hub's page: key=value lines, Hyprland's own where nothing is set, and whether there's a touchpad
function M.values()
	local lines = { "touchpad=" .. tostring(#M.touchpads() > 0) }
	for key in pairs(KEYS) do
		local value = used[key]
		if value == nil then
			value = hl.get_config("input." .. key:gsub("^touchpad_", "touchpad."))
		end
		lines[#lines + 1] = key .. "=" .. tostring(value)
	end
	return table.concat(lines, "\n")
end

return M
