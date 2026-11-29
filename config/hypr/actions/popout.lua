-- Popout (picture-in-picture): a small floating window, pinned on every workspace, on top.
-- Toggled from SUPER + P (config/bindings.lua) and the iris dot on the title bar (config/plugins.lua).
local M = {}

function M.toggle()
	local active = hl.get_active_window()
	if active == nil then
		return
	end
	if active.pinned then
		hl.dispatch(hl.dsp.window.pin({ window = active }))
		hl.dispatch(hl.dsp.window.float({ window = active }))
	else
		hl.dispatch(hl.dsp.window.float({ window = active, action = "enable" })) -- it may float already
		hl.dispatch(hl.dsp.window.resize({ x = 640, y = 360, window = active }))
		hl.dispatch(hl.dsp.window.center({ window = active }))
		hl.dispatch(hl.dsp.window.pin({ window = active }))
		hl.dispatch(hl.dsp.window.alter_zorder({ mode = "top", window = active }))
	end
end

return M
