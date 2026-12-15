-- The rules set per app from Quickshell (the dock's right-click menu, the hub's Window Rules page): open on a workspace,
-- always float, or a game (shown as soon as drawn: tearing, less input lag). config/rules.lua has the ones that come
-- with the desktop and applies these after them, so these win.
--
-- Kept in ~/.local/state/hypr/rules, one app a line: its class, then its rules, a tab between each
-- ("obs	workspace=6", "pavucontrol	float", "eldenring.exe	workspace=4	game"). Quickshell reads the file too
-- (services/windows/AppRules.qml); only this writes it.
local state = require("lib.state")
local floating = require("actions.floating")

local M = {}

local FILE = "rules"

-- class -> { workspace = number or nil, float = bool, game = bool }
function M.read()
	local rules = {}
	for line in (state.read(FILE) or ""):gmatch("[^\n]+") do
		local fields = {}
		for field in line:gmatch("[^\t]+") do
			fields[#fields + 1] = field
		end
		local class = fields[1]
		if class ~= nil then
			local rule = { float = false, game = false }
			for i = 2, #fields do
				local ws = fields[i]:match("^workspace=(%d+)$")
				if ws ~= nil then
					rule.workspace = tonumber(ws)
				elseif fields[i] == "float" or fields[i] == "game" then
					rule[fields[i]] = true
				end
			end
			rules[class] = rule
		end
	end
	return rules
end

local function empty(rule)
	return rule.workspace == nil and not rule.float and not rule.game
end

local function write(rules)
	local classes = {}
	for class in pairs(rules) do
		classes[#classes + 1] = class
	end
	table.sort(classes)
	local lines = {}
	for _, class in ipairs(classes) do
		local rule = rules[class]
		local fields = { class }
		if rule.workspace ~= nil then
			fields[#fields + 1] = "workspace=" .. rule.workspace
		end
		if rule.float then
			fields[#fields + 1] = "float"
		end
		if rule.game then
			fields[#fields + 1] = "game"
		end
		lines[#lines + 1] = table.concat(fields, "\t") .. "\n"
	end
	state.write(FILE, table.concat(lines))
end

-- the class as a regex matching it alone (Hyprland's are RE2)
local function pattern(class)
	return "^" .. class:gsub("[%^%$%(%)%%%.%[%]%*%+%-%?%{%}%|\\]", "\\%0") .. "$"
end

-- the window rules, from config/rules.lua on every load
function M.apply()
	local i = 0
	for class, rule in pairs(M.read()) do
		i = i + 1
		local match = { class = pattern(class) }
		if rule.workspace ~= nil then
			hl.window_rule({ name = "app-workspace-" .. i, match = match, workspace = tostring(rule.workspace) })
		end
		if rule.float then
			hl.window_rule({
				name = "app-float-" .. i,
				match = match,
				float = true,
				center = true,
				size = { "monitor_w*" .. floating.fraction, "monitor_h*" .. floating.fraction },
			})
		end
		if rule.game then
			hl.window_rule({ name = "app-game-" .. i, match = match, immediate = true })
		end
	end
end

-- `changes`: some of workspace (0: none), float, game. The rules apply to the windows that open from now on (a reload
-- makes them); the app's open windows go to the workspace, or float, at once
function M.set(class, changes)
	local rules = M.read()
	local rule = rules[class] or { float = false, game = false }
	if changes.workspace ~= nil then
		rule.workspace = changes.workspace > 0 and changes.workspace or nil
	end
	if changes.float ~= nil then
		rule.float = changes.float
	end
	if changes.game ~= nil then
		rule.game = changes.game
	end
	rules[class] = not empty(rule) and rule or nil
	write(rules)

	for _, w in ipairs(hl.get_windows()) do
		if w.class == class and w.mapped then
			if changes.workspace ~= nil and changes.workspace > 0 then
				hl.dispatch(hl.dsp.window.move({ workspace = changes.workspace, window = w, follow = false }))
			end
			if changes.float == true and not w.floating then
				floating.toggle(w)
			end
		end
	end
	hl.exec_cmd("hyprctl reload")
end

return M
