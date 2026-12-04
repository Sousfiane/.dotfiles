-- Floating: toggles a window between tiled and floating; a window that floats is sized 875x600 and centred. One that
-- is fullscreen leaves it for that, whatever it was before.
-- Toggled from SUPER + SHIFT + F (config/binds/windows.lua) and the foam dot on the title bar (actions/titlebar.lua). The
-- size is also what the windows that always float open at (config/rules.lua).
local fullscreen = require("lib.fullscreen")

local M = {}

M.size = { x = 875, y = 600 }

-- `w`: the active window without one
function M.toggle(w)
	w = w or hl.get_active_window()
	if w == nil then
		return
	end
	local float = fullscreen.leave(w) or not w.floating
	hl.dispatch(hl.dsp.window.float({ window = w, action = float and "enable" or "disable" }))
	if float then
		hl.dispatch(hl.dsp.window.resize({ x = M.size.x, y = M.size.y, window = w }))
		hl.dispatch(hl.dsp.window.center({ window = w }))
	end
end

return M
