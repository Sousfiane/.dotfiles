-- Stacking: several windows in one column of the strip (SUPER + SHIFT + J / K, config/bindings.lua). A window alone in
-- its column joins the one on that side, under its windows; one in a stack leaves it for a column of its own, on the
-- other side, so the same key again undoes it.
local M = {}

local column = require("lib.column")

local function toggle(side, back)
	local w = hl.get_active_window()
	if w == nil or w.floating or w.workspace == nil then
		return
	end
	hl.dispatch(hl.dsp.layout("consume_or_expel " .. (#column(w) > 1 and back or side)))
end

function M.left()
	toggle("prev", "next")
end

function M.right()
	toggle("next", "prev")
end

return M
