-- Floating: toggles a window between tiled and floating; a window that floats is sized half the screen each way
-- and centred. One that
-- is fullscreen leaves it for that, whatever it was before.
-- Toggled from SUPER + SHIFT + F (config/binds/windows.lua) and the foam dot on the title bar (actions/titlebar.lua). The
-- size is also what the windows that always float open at (config/rules.lua).
local fullscreen = require("lib.fullscreen")
local screen = require("lib.screen")
local wsmode = require("actions.wsmode")

local M = {}

M.fraction = 0.5 -- of the screen's width and height

-- `w`: the active window without one
function M.toggle(w)
	w = w or hl.get_active_window()
	if w == nil then
		return
	end
	local float = fullscreen.leave(w) or not w.floating
	hl.dispatch(hl.dsp.window.float({ window = w, action = float and "enable" or "disable" }))
	if float then
		local size = screen.fraction(w, M.fraction)
		if size then
			hl.dispatch(hl.dsp.window.resize({ x = size.x, y = size.y, window = w }))
		end
		hl.dispatch(hl.dsp.window.center({ window = w }))
		wsmode.mark(w, true) -- its workspace is floating now (tiled again, it isn't: wsmode.lua)
	end
end

return M
