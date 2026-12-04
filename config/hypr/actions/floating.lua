-- Floating: toggles a window between tiled and floating; a window that floats is sized half the screen each way and
-- centred, and its workspace is floating or mixed (actions/wsmode.lua). One that is fullscreen leaves it for that,
-- whatever it was before.
-- Toggled from SUPER + SHIFT + F (config/binds/windows.lua) and the foam dot on the title bar (actions/titlebar.lua).
-- The size is also what the windows that always float open at (config/rules.lua).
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
	if not fullscreen.leave(w) and w.floating then
		hl.dispatch(hl.dsp.window.float({ window = w, action = "disable" })) -- not floated any more: wsmode.lua
		return
	end
	local s = screen.around(w)
	if s == nil then
		hl.dispatch(hl.dsp.window.float({ window = w, action = "enable" }))
		wsmode.mark(w, true)
		return
	end
	local size, at = wsmode.centre(s)
	wsmode.float(w, at, size)
end

return M
