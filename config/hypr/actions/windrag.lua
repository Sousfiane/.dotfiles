-- A window dragged by the mouse (its title bar, SUPER + left click): told to Quickshell, whose bars take it on
-- their workspace dots (quickshell/services/shell/Ws.qml). Hyprland sends no event for a drag and gives layers no
-- pointer motion during one, so it's worked out here, and sent as custom events (hl.dsp.event):
--   windrag,move,X,Y   the cursor, from the moment the window follows it (layout coordinates)
--   windrag,end,X,Y    let go
--   windrag,cancel     the window closed
-- drop(), below, is what Quickshell then runs. The drag is told to actions/snap.lua too, which floats a tiled window
-- dragged by its title bar and let go in the middle, and puts any window let go on an edge into the tiled layout.
-- For it, the drag also notes whether the window was tiled (Hyprland floats it for the drag, a state change Lua hears
-- just after the drag's focus, or just before; actions/wsmode.lua counts it as tiled till the drop) and whether SUPER
-- was held as it began (SUPER + left click drags a window by its body, and keeps a tiled one tiled).
--
-- Hyprland focuses the window again, for this reason, as a drag starts and as it ends (DragController.cpp). It
-- does so elsewhere too, so the start only counts once the window has moved along with the cursor, which a
-- resize and a click never do. Watched WAIT ms at most for that: Hyprland tells no button let go.
local snap = require("actions.snap")
local wsmode = require("actions.wsmode")

local M = {}

local STATE_CHANGE = 128 -- Desktop::FOCUS_REASON_DESKTOP_STATE_CHANGE (FocusState.hpp)
local START = 8 -- px along with the cursor before it's a drag
local SLACK = 4 -- px the window may be off by (rounding)
local GIVE_UP = 60 -- px the cursor went without it
local TICK = 16 -- ms between two looks
local WAIT = 2000 -- ms a focus is watched for a drag to start

local SUPER = { [133] = true, [134] = true } -- Super_L, Super_R (xkb keycodes)

local watch = nil -- { window, at, size, cursor, monitor, super, tiled, box, ticks }, as the drag began; box as last
-- seen, ticks the looks before it's a drag
local super = false -- SUPER held
local dragging = false
local last = nil -- what drop() acts on: the watch of the drag that just ended
local sent = nil -- the cursor last told
local lifting = nil -- the address of a window Hyprland floated before any focus: lifted, if the next focus is its

local function tell(what, pos)
	hl.dispatch(
		hl.dsp.event(
			pos and ("windrag,%s,%d,%d"):format(what, math.floor(pos.x), math.floor(pos.y)) or "windrag," .. what
		)
	)
end

-- the drag over some other way than let go (the window closed, or left behind), or what was watched no drag
local function cancel()
	if dragging then
		tell("cancel")
		snap.cancel()
	end
	wsmode.release()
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
		watch.ticks = watch.ticks + 1
		if watch.ticks * TICK > WAIT then -- no drag, the cursor still: a focus for something else
			watch = nil
			return
		end
		local moved = math.max(math.abs(dx), math.abs(dy))
		if moved < START then
			return
		end
		-- a resize by the border changes the size and never lifts a tiled window: a lifted one is dragged, though
		-- Hyprland may size it again just after (a window of the stack grows a little), so its size isn't looked at
		local resized = not watch.tiled and (size.x ~= watch.size.x or size.y ~= watch.size.y)
		if resized or off > SLACK then
			if moved > GIVE_UP then
				watch = nil
			end
			return
		end
		dragging, sent = true, nil
		watch.box = { at = at, size = size }
	elseif off > GIVE_UP then -- it was left behind, whatever ended the drag
		cancel()
		return
	end
	if sent == nil or sent.x ~= pos.x or sent.y ~= pos.y then
		sent = pos
		tell("move", pos)
		snap.move(w, pos, watch)
		watch.box = { at = w.at, size = w.size } -- after snap.move: it may have resized it
	end
end, { timeout = TICK, type = "repeat" })
timer:set_enabled(false)

hl.on("window.active", function(w, reason)
	if reason ~= STATE_CHANGE or w == nil then
		return
	end
	local lifted = lifting == w.address -- only by the focus right after
	lifting = nil
	if dragging and watch ~= nil and w.address == watch.window.address then
		dragging, last, watch = false, watch, nil
		wsmode.release()
		local pos = hl.get_cursor_pos()
		snap.drop(w, pos, last)
		tell("end", pos)
		return
	end
	if dragging or w.pinned then -- a pinned window is on every workspace
		return
	end
	if lifted then
		wsmode.hold(w.address)
	end
	watch = {
		window = w,
		at = w.at,
		size = w.size,
		cursor = hl.get_cursor_pos(),
		monitor = w.monitor and w.monitor.name,
		super = super,
		tiled = lifted,
		ticks = 0,
	}
	timer:set_enabled(true)
end)

-- a tiled window Hyprland floats as a drag begins: Lua hears it just after the drag's focus (or just before, kept for
-- that focus). Not one floated by actions/wsmode.lua
hl.on("window.update_state", function(w, changes)
	if w == nil or changes.float ~= true or dragging or wsmode.busy() then
		return
	end
	if watch ~= nil and watch.window.address == w.address then
		if not watch.tiled then
			watch.tiled = true
			wsmode.hold(w.address)
		end
	else
		lifting = w.address
	end
end)

hl.on("input.keyboard.key", function(code, _, state)
	if SUPER[code] then
		super = state ~= 0
	end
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
