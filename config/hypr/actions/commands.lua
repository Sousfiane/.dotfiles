-- What Quickshell asks of Hyprland that is only a dispatcher (quickshell/services/util/Hypr.qml): the shell names a
-- function here and never Hyprland's own API, so a change to that API is fixed in Lua alone.
local M = {}

-- a window by its address ("0x5a1b…", as Quickshell has it)
local function window(address)
	return "address:" .. address
end

function M.focus_window(address)
	hl.dispatch(hl.dsp.focus({ window = window(address) }))
end

function M.close_window(address)
	hl.dispatch(hl.dsp.window.close({ window = window(address) }))
end

function M.focus_workspace(id)
	hl.dispatch(hl.dsp.focus({ workspace = id }))
end

-- the first one without a window
function M.focus_empty_workspace()
	hl.dispatch(hl.dsp.focus({ workspace = "emptym" }))
end

function M.move_workspace(id, monitor)
	hl.dispatch(hl.dsp.workspace.move({ workspace = id, monitor = monitor }))
end

-- a message to the scrolling layout
function M.layout(message)
	hl.dispatch(hl.dsp.layout(message))
end

function M.dpms(on)
	hl.dispatch(hl.dsp.dpms({ action = on and "on" or "off" }))
end

return M
