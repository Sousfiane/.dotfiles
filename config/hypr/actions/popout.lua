-- Popout (picture-in-picture): a small floating window, pinned on every workspace, on top. A fullscreen window leaves
-- it for that.
-- Toggled from SUPER + P (config/binds/windows.lua) and the iris dot on the title bar (actions/titlebar.lua).
local fullscreen = require("lib.fullscreen")

local M = {}

-- `w`: the active window without one
function M.toggle(w)
	w = w or hl.get_active_window()
	if w == nil then
		return
	end
	local out = fullscreen.leave(w) or not w.pinned
	if not out then
		hl.dispatch(hl.dsp.window.pin({ window = w }))
		hl.dispatch(hl.dsp.window.float({ window = w }))
		return
	end
	hl.dispatch(hl.dsp.window.float({ window = w, action = "enable" })) -- it may float already
	hl.dispatch(hl.dsp.window.resize({ x = 640, y = 360, window = w }))
	hl.dispatch(hl.dsp.window.center({ window = w }))
	hl.dispatch(hl.dsp.window.pin({ window = w, action = "enable" }))
	hl.dispatch(hl.dsp.window.alter_zorder({ mode = "top", window = w }))
end

return M
