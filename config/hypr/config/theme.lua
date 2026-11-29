-- The system theme, from the merged theme (~/.local/state/theme/current.lua: theme.json in config/theme,
-- the fonts picked and the current palette, put together by merge.sh, which writes current.json
-- for quickshell, kitty, Neovim and tmux). Hyprland reads it on start and on `hyprctl reload`.
--
--   local theme = require("config.theme")
--   theme.colors.muted              "#6e6a86"
--   theme.rgb("muted")              "rgb(6e6a86)"
--   theme.rgba("base", 0.8)         "rgba(191724cc)"
--   theme.radius.medium, theme.font.mono, theme.opacity.terminal

local home = os.getenv("HOME")
local current = home .. "/.local/state/theme/current.lua"

-- written first by merge.sh if it isn't there yet (a new machine)
local file = io.open(current, "r")
if file then
	file:close()
else
	os.execute("'" .. home .. "/.config/theme/merge.sh'")
end
local theme = dofile(current)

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
