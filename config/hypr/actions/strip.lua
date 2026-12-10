-- The bar's minimap (quickshell/services/windows/Strip.qml) follows the columns through Hyprland's events. A column
-- resized (SUPER + R, dragging its edge), two swapped, or the screens laid out again send none: it's told with a
-- custom event (hl.dsp.event), "strip", and reads the windows again.
local M = {}

function M.tell()
	hl.dispatch(hl.dsp.event("strip"))
end

-- a bind's action: `dsp`, then the minimap told
function M.after(dsp)
	return function()
		hl.dispatch(dsp)
		M.tell()
	end
end

hl.on("monitor.layout_changed", M.tell)

return M
