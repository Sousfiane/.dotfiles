-- Floating: toggles a window between tiled and floating; a window that floats is sized two thirds of the screen each
-- way and centred, and its workspace is floating or mixed (actions/wsmode.lua). One that is fullscreen leaves it for that,
-- whatever it was before.
-- Toggled from SUPER + SHIFT + F (config/binds/windows.lua) and the foam dot on the title bar (actions/titlebar.lua).
-- The size is also what a workspace floated whole cascades its windows at (actions/wsmode.lua), and what a tiled
-- window dragged out by its title bar shrinks to (actions/snap.lua).
local fullscreen = require("lib.fullscreen")
local screen = require("lib.screen")
local wsmode = require("actions.wsmode")

local M = {}

M.fraction = 2 / 3 -- of the screen's width and height: 1280 x 720 on a 1080p screen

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
