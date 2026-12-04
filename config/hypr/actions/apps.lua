-- Focus or open, as clicking an app in macOS's Dock: SUPER + B, C, E (config/binds/apps.lua) go to the app's most
-- recently used window wherever it is (its workspace shown, the strip scrolled to it), or open the app when it isn't
-- running: on its workspace if it has one (config/rules.lua), where you are otherwise. Pressed again while the app is
-- in front, they go through its other windows. The terminal (SUPER + Return) isn't one of them: it always opens a new
-- one.
--
-- Which app is the default one for a type of file or link (mimeapps.list: the hub's Default Apps page), looked up at
-- each press.
local M = {}

local HOME = os.getenv("HOME")
local MIMEAPPS = (os.getenv("XDG_CONFIG_HOME") or HOME .. "/.config") .. "/mimeapps.list"

-- the value of `key` in the section `section` of an ini file, or nil
local function ini(path, section, key)
	local file = io.open(path, "r")
	if file == nil then
		return nil
	end
	local inside, value = false, nil
	for line in file:lines() do
		local header = line:match("^%[(.-)%]%s*$")
		if header ~= nil then
			inside = header == section
		elseif inside then
			local k, v = line:match("^([^=]-)%s*=%s*(.-)%s*$")
			if k == key then
				value = v
				break
			end
		end
	end
	file:close()
	return value
end

-- the desktop file of the default app for `type` ("zen.desktop"), or nil
local function default(type)
	local value = ini(MIMEAPPS, "Default Applications", type)
	return value and value:match("^[^;]+%.desktop")
end

-- the class its windows have, lowercase: what its desktop file says, or its name
local function class(desktop)
	local dirs = (os.getenv("XDG_DATA_HOME") or HOME .. "/.local/share")
		.. ":"
		.. (os.getenv("XDG_DATA_DIRS") or "/usr/local/share:/usr/share")
	for dir in dirs:gmatch("[^:]+") do
		local said = ini(dir .. "/applications/" .. desktop, "Desktop Entry", "StartupWMClass")
		if said ~= nil and said ~= "" then
			return said:lower()
		end
	end
	return (desktop:gsub("%.desktop$", "")):lower()
end

-- a bind's action for the default app of `type`; `fallback` is the desktop file when there's none
function M.focus_or_open(type, fallback)
	return function()
		local desktop = default(type) or fallback
		local wanted = class(desktop)
		local windows = {}
		for _, w in ipairs(hl.get_windows()) do
			if w.class:lower() == wanted and w.mapped and not w.hidden then
				windows[#windows + 1] = w
			end
		end
		if #windows == 0 then
			hl.exec_cmd("uwsm-app -- '" .. desktop:gsub("'", "") .. "'")
			return
		end
		table.sort(windows, function(a, b)
			return a.focus_history_id < b.focus_history_id
		end)
		-- in front already: the one used longest ago, so pressing again goes round them all
		local target = windows[1]
		if target.focus_history_id == 0 and #windows > 1 then
			target = windows[#windows]
		end
		hl.dispatch(hl.dsp.focus({ window = target }))
	end
end

return M
