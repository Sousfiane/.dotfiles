-- The width a new column of the strip takes: the whole screen, or half of it. Toggled from SUPER + SHIFT + W
-- (config/binds/windows.lua); every column of the active workspace takes the new width too.
-- Kept in ~/.local/state/hypr/colwidth, so it outlives a reload and the session.
local state = require("lib.state")

local M = {}

local FULL, HALF = 1.0, 0.5

local function apply(width)
	hl.config({ scrolling = { column_width = width } })
end

function M.toggle()
	local width = state.line("colwidth") == "half" and FULL or HALF
	state.write("colwidth", width == HALF and "half\n" or "full\n")
	apply(width)
	hl.dispatch(hl.dsp.layout("colresize all " .. width))
end

-- the width kept from before, over config/layout.lua's
if state.line("colwidth") == "half" then
	apply(HALF)
end

return M
