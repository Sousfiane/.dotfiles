-- The rules of each app: open on a workspace, always float, a game (shown as soon as drawn: tearing, less input lag).
-- Set in Quickshell (the dock's right-click menu, the hub's Window Rules page), applied by config/rules.lua on every
-- load: the ones that are how the desktop works (the shell's own windows, picture-in-picture) stay there.
--
-- Kept in ~/.local/state/hypr/rules, one app a line, a tab between its fields: its class (any case), or "re:" and a
-- regex for many (Steam's games), then "name=" for one that isn't an app's, "workspace=N", "float", "game". Quickshell
-- reads the file too (services/windows/AppRules.qml); only this writes it. It starts as DEFAULTS, which the page can
-- bring back.
local state = require("lib.state")
local screen = require("lib.screen")
local floating = require("actions.floating")

local M = {}

local FILE = "rules"
local HEADER = "# per-app rules, set from Quickshell (hypr/actions/rules.lua)"

-- Each workspace has its theme: 1 terminal, 2 browser, 3 chat, 4 games, 5 media, 6 creation. Anything else opens where
-- you are. Games: Steam, its web helper and every Proton game (steam_app_*, also what Heroic's umu runs give); a game
-- that picks its own class (a native one, one in plain Wine: its .exe) is added from the dock.
local DEFAULTS = {
	{ key = "kitty", workspace = 1 },
	{ key = "zen", workspace = 2 },
	{ key = "vesktop", workspace = 3 },
	{ key = "re:^steam.*$", name = "Steam and its games", workspace = 4, game = true },
	{ key = "heroic", workspace = 4 },
	{ key = "gamescope", workspace = 4, game = true },
	{ key = "cs2", workspace = 4, game = true },
	{ key = "re:^(org\\.prismlauncher\\.)?prismlauncher$", name = "Prism Launcher", workspace = 4 },
	{ key = "re:^minecraft.*$", name = "Minecraft", workspace = 4, game = true },
	{ key = "spotify", workspace = 5 },
	{ key = "vlc", workspace = 5 },
	{ key = "obs", workspace = 6 },
	{ key = "re:^gimp.*$", name = "GIMP", workspace = 6 },
	{ key = "reaper", workspace = 6 },
	{ key = "vegas130.exe", name = "Vegas Pro", workspace = 6 },
	{ key = "org.localsend.localsend_app", float = true },
	{ key = "nm-connection-editor", float = true },
	{ key = "org.gnome.NautilusPreviewer", float = true },
}

-- whether a rule's key is a regex, not one app's class
local function is_regex(key)
	return key:sub(1, 3) == "re:"
end

local function empty(rule)
	return rule.workspace == nil and not rule.float and not rule.game
end

-- the rules in order: the regexes first, then the apps, each set alone coming after (and so over) any regex
local function sorted(rules)
	table.sort(rules, function(a, b)
		local ra, rb = is_regex(a.key), is_regex(b.key)
		if ra ~= rb then
			return ra
		end
		return a.key:lower() < b.key:lower()
	end)
	return rules
end

local function write(rules)
	local lines = { HEADER .. "\n" }
	for _, rule in ipairs(sorted(rules)) do
		if not empty(rule) then
			local fields = { rule.key }
			if rule.name ~= nil then
				fields[#fields + 1] = "name=" .. rule.name
			end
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
	end
	state.write(FILE, table.concat(lines))
end

-- a copy of DEFAULTS, which set() can change
local function defaults()
	local rules = {}
	for i, r in ipairs(DEFAULTS) do
		rules[i] = {
			key = r.key,
			name = r.name,
			workspace = r.workspace,
			float = r.float == true,
			game = r.game == true,
		}
	end
	return rules
end

-- the rules, in order; DEFAULTS written first when there's no file of these yet (no header: none, or an older one)
function M.read()
	local text = state.read(FILE)
	if text == nil or text:sub(1, #HEADER) ~= HEADER then
		local rules = defaults()
		write(rules)
		return sorted(rules)
	end
	local rules = {}
	for line in text:gmatch("[^\n]+") do
		if line:sub(1, 1) ~= "#" then
			local rule = { float = false, game = false }
			for field in line:gmatch("[^\t]+") do
				if rule.key == nil then
					rule.key = field
				elseif field:match("^workspace=%d+$") then
					rule.workspace = tonumber(field:match("%d+"))
				elseif field:sub(1, 5) == "name=" then
					rule.name = field:sub(6)
				elseif field == "float" or field == "game" then
					rule[field] = true
				end
			end
			if rule.key ~= nil then
				rules[#rules + 1] = rule
			end
		end
	end
	return sorted(rules)
end

-- what a rule's key matches, as Hyprland's RE2 regex, any case: a regex as it is, a class alone
local function pattern(key)
	if is_regex(key) then
		return "(?i)" .. key:sub(4)
	end
	return "(?i)^" .. key:gsub("[%^%$%(%)%%%.%[%]%*%+%-%?%{%}%|\\]", "\\%0") .. "$"
end

-- the window rules, from config/rules.lua on every load
function M.apply()
	for i, rule in ipairs(M.read()) do
		local match = { class = pattern(rule.key) }
		if rule.workspace ~= nil then
			hl.window_rule({ name = "app-workspace-" .. i, match = match, workspace = tostring(rule.workspace) })
		end
		if rule.float then
			hl.window_rule({
				name = "app-float-" .. i,
				match = match,
				float = true,
				center = true,
				size = screen.rule_size(floating.fraction),
			})
		end
		if rule.game then
			hl.window_rule({ name = "app-game-" .. i, match = match, immediate = true })
		end
	end
end

-- `changes`: some of workspace (0: none), float, game. The rules apply to the windows that open from now on (a reload
-- makes them); an app's open windows go to the workspace, or float, at once
function M.set(key, changes)
	local rules = M.read()
	local rule = nil
	for _, r in ipairs(rules) do
		if r.key == key then
			rule = r
		end
	end
	if rule == nil then
		rule = { key = key, float = false, game = false }
		rules[#rules + 1] = rule
	end
	if changes.workspace ~= nil then
		rule.workspace = changes.workspace > 0 and changes.workspace or nil
	end
	if changes.float ~= nil then
		rule.float = changes.float
	end
	if changes.game ~= nil then
		rule.game = changes.game
	end
	write(rules)

	if not is_regex(key) then
		for _, w in ipairs(hl.get_windows()) do
			if w.class:lower() == key:lower() and w.mapped then
				if changes.workspace ~= nil and changes.workspace > 0 then
					hl.dispatch(hl.dsp.window.move({ workspace = changes.workspace, window = w, follow = false }))
				end
				if changes.float == true and not w.floating then
					floating.toggle(w)
				end
			end
		end
	end
	hl.exec_cmd("hyprctl reload")
end

-- DEFAULTS again, instead of every change
function M.reset()
	write(defaults())
	hl.exec_cmd("hyprctl reload")
end

return M
