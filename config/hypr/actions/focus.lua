-- Focus a window with the cursor left where it is: the dock's clicks (quickshell/services/windows/Windows.qml).
-- Hyprland takes the cursor to a window focused by a dispatcher, which suits the keyboard, not a hand on the mouse.
local M = {}

function M.still(address)
	local w = hl.get_window("address:" .. address)
	if w == nil then
		return
	end
	local warps = hl.get_config("cursor.no_warps")
	hl.config({ cursor = { no_warps = true } })
	hl.dispatch(hl.dsp.focus({ window = w }))
	hl.config({ cursor = { no_warps = warps == true } })
end

return M
