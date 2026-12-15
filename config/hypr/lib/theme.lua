-- The system theme, from the merged theme (~/.local/state/theme/current.lua: theme.json in config/theme,
-- the fonts picked and the current palette, put together by merge.py, which writes current.json
-- for quickshell, kitty, Neovim and tmux). Hyprland reads it on start and on `hyprctl reload`.
--
--   local theme = require("lib.theme")
--   theme.colors.muted              "#6e6a86"
--   theme.rgb("muted")              "rgb(6e6a86)"
--   theme.rgba("base", 0.8)         "rgba(191724cc)"
--   theme.radius.medium, theme.font.mono, theme.opacity.terminal
--   theme.classes.floatingTerminal  "FloatingTerm"
--   theme.motion.curves.enter       { 0.16, 1, 0.3, 1 }   theme.motion.durations.normal   200 (ms)

local made, theme = pcall(dofile, os.getenv("HOME") .. "/.local/state/theme/current.lua")
if not made then
	-- not merged yet (a new machine), or unreadable: what the config asks for, in Rosé Pine Moon; no title bars (plugins.lua)
	theme = {
		colors = { base = "#232136", muted = "#6e6a86", subtle = "#908caa", text = "#e0def4" },
		radius = { small = 3, medium = 6, large = 6 },
		opacity = { panel = 0.95, control = 0.75, terminal = 0.8 },
		font = { mono = "monospace" },
	}
end

-- the window classes the shell goes by too (the floating terminal's), also where a merged theme from before them has
-- none
theme.classes = theme.classes or { floatingTerminal = "FloatingTerm" }

-- theme.json's motion, also where a merged theme from before it has none
theme.motion = theme.motion
	or {
		curves = {
			move = { 0.77, 0, 0.175, 1 },
			enter = { 0.16, 1, 0.3, 1 },
			exit = { 0.7, 0, 0.84, 0 },
			spring = { 0.32, 1.2, 0.5, 1 },
		},
		durations = { fast = 120, normal = 200, out = 150, resize = 150, slow = 350, barIn = 140, barOut = 100, spring = 300 },
	}

-- a palette colour's hex digits, without the "#"
local function hex(name)
	local value = theme.colors[name]
	if not value then
		error("theme: no colour named '" .. tostring(name) .. "'", 3)
	end
	return value:sub(2)
end

function theme.rgb(name)
	return "rgb(" .. hex(name) .. ")"
end

-- `name` with opacity `alpha` (0..1)
function theme.rgba(name, alpha)
	return ("rgba(%s%02x)"):format(hex(name), math.floor(alpha * 255 + 0.5))
end

return theme
