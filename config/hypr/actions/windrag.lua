-- A window dragged by the mouse (its title bar, SUPER + left click): told to Quickshell, whose bars take it on
-- their workspace dots (quickshell/services/shell/Ws.qml). Hyprland sends no event for a drag and gives layers no
-- pointer motion during one, so it's worked out here, and sent as custom events (hl.dsp.event):
--   windrag,move,X,Y   the cursor, from the moment the window follows it (layout coordinates)
--   windrag,end,X,Y    let go
--   windrag,cancel     the window closed, or was left behind
-- drop(), below, is what Quickshell then runs.
--
-- Hyprland focuses the window again, for this reason, as a drag starts and as it ends (DragController.cpp). It
-- does so elsewhere too, so the start only counts once the window has moved along with the cursor, which a
-- resize and a click never do.
local M = {}

local strip = require("actions.strip")

local STATE_CHANGE = 128 -- Desktop::FOCUS_REASON_DESKTOP_STATE_CHANGE (FocusState.hpp)
local START = 8 -- px along with the cursor before it's a drag
local SLACK = 4 -- px the window may be off by (rounding)
local GIVE_UP = 60 -- px the cursor went without it

local watch = nil -- { window, at, size, cursor, monitor }, as the drag began
local dragging = false
local last = nil -- what drop() acts on: the watch of the drag that just ended
local sent = nil -- the cursor last told

local function tell(what, pos)
	hl.dispatch(
		hl.dsp.event(
			pos and ("windrag,%s,%d,%d"):format(what, math.floor(pos.x), math.floor(pos.y)) or "windrag," .. what
		)
	)
end

-- the drag is over without a drop
local function cancel()
	if dragging then
		tell("cancel")
	end
	watch, dragging = nil, false
end

local timer
timer = hl.timer(function()
	if watch == nil then
		timer:set_enabled(false)
		return
	end
	local w, pos = watch.window, hl.get_cursor_pos()
	if pos == nil or not w.mapped then
		cancel()
		return
	end
	local at, size = w.at, w.size
	local dx, dy = pos.x - watch.cursor.x, pos.y - watch.cursor.y
	local off = math.max(math.abs(at.x - watch.at.x - dx), math.abs(at.y - watch.at.y - dy))
	if not dragging then
		local moved = math.max(math.abs(dx), math.abs(dy))
		if moved < START then
			return
		end
		local resized = size.x ~= watch.size.x or size.y ~= watch.size.y
		if resized or off > SLACK then
			if moved > GIVE_UP then
				watch = nil
			end
			return
		end
		dragging, sent = true, nil
	elseif off > GIVE_UP then -- it was left behind, whatever ended the drag
		cancel()
		return
	end
	if sent == nil or sent.x ~= pos.x or sent.y ~= pos.y then
		sent = pos
		tell("move", pos)
	end
end, { timeout = 16, type = "repeat" })
timer:set_enabled(false)

hl.on("window.active", function(w, reason)
	if reason ~= STATE_CHANGE or w == nil then
		return
	end
	-- every drag starts and ends here, a resize too: the columns may have changed (the minimap)
	strip.tell()
	if dragging and watch ~= nil and w.address == watch.window.address then
		dragging, last, watch = false, watch, nil
		tell("end", hl.get_cursor_pos())
		return
	end
	if dragging or w.pinned then -- a pinned window is on every workspace
		return
	end
	watch = {
		window = w,
		at = w.at,
		size = w.size,
		cursor = hl.get_cursor_pos(),
		monitor = w.monitor and w.monitor.name,
	}
	timer:set_enabled(true)
end)

-- The dragged window to workspace `id`, shown on `monitor` if it's a new one, and focused there. The focus goes
-- by the workspace: going by the window would warp the cursor off the bar.
function M.drop(id, monitor)
	local d = last
	last = nil
	if d == nil or not d.window.mapped then
		return
	end
	local w, new = d.window, hl.get_workspace(tostring(id)) == nil
	hl.dispatch(hl.dsp.window.move({ workspace = id, window = w, follow = false }))
	if new then
		hl.dispatch(hl.dsp.workspace.move({ workspace = id, monitor = monitor }))
	end
	hl.dispatch(hl.dsp.focus({ workspace = id }))
	if w.floating then
		-- it was let go under the bar: back to where it was taken from, or the middle of its new monitor
		if w.monitor and w.monitor.name == d.monitor then
			hl.dispatch(hl.dsp.window.move({ x = d.at.x, y = d.at.y, window = w }))
		else
			hl.dispatch(hl.dsp.window.center({ window = w }))
		end
	end
end

return M
