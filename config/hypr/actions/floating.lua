-- Floating: toggles a window between tiled and floating; a window that floats goes back where it last floated, or is
-- sized two thirds of the screen each way and centred (actions/wsmode.lua's FRACTION, which a workspace floated whole
-- cascades its windows at); its workspace floats once every window does. One that is fullscreen leaves it for that,
-- whatever it was before.
-- Toggled from SUPER + SHIFT + F (config/binds/windows.lua) and the foam dot on the title bar (actions/titlebar.lua).
local fullscreen = require("lib.fullscreen")
local screen = require("lib.screen")
local wsmode = require("actions.wsmode")

local M = {}

-- `w`: the active window without one
function M.toggle(w)
	w = w or hl.get_active_window()
	if w == nil then
		return
	end
	if not fullscreen.leave(w) and w.floating then
		wsmode.remember(w)
		hl.dispatch(hl.dsp.window.float({ window = w, action = "disable" })) -- not floated any more: wsmode.lua
		return
	end
	local s = screen.around(w)
	if s == nil then
		hl.dispatch(hl.dsp.window.float({ window = w, action = "enable" }))
		wsmode.mark(w, true)
		return
	end
	local b = wsmode.spot(w, s)
	wsmode.float(w, b.at, b.size)
end

return M
