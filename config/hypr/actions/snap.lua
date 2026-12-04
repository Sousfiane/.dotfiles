-- What a window dragged by the mouse becomes, told by actions/windrag.lua as the drag goes. The edges of the screen
-- put it into the tiled layout (master: a main window on the left, the stack on the right), the middle leaves it
-- floating:
--   the left edge                         the main window; the one it replaces goes into the stack
--   the right edge, its upper half        the top of the stack
--   the right edge, its lower half        the bottom of the stack
--   the top edge, its middle half         tiled where a new window goes: the bottom of the stack
--   anywhere else                         floating where it's let go (a tiled window comes out of the layout)
-- The top edge's ends are the bar's: a window let go there goes to a workspace (windrag.lua), and is left as it was.
-- On a floating workspace (actions/wsmode.lua) the edges leave it floating instead, laid out as tiles would be: the
-- left half for the left edge, the right half for the right edge (either half of it), the whole room for the top.
-- A tiled window dragged with SUPER held is moved within the layout by Hyprland itself, none of this.
--
-- The strip of an edge is EDGE px wide, INNER where the screen touches another one: the cursor doesn't stop at that
-- edge, it goes on to the next screen. While the cursor is on one, the place the window would take there is told to
-- Quickshell, worked out from the tiled windows as master would place it ("snap,X,Y,W,H" in layout coordinates,
-- "snap,none"): the whole screen when none is tiled, half of it beside one, a slot of the stack beside more; drawn
-- by quickshell/modules/workspaces/SnapPreview.qml. All read once as the drag starts: the screens, their strips and the
-- place each strip would give (the layout doesn't change while a window is dragged), so a step of the drag is a
-- look through a handful of boxes.
-- The places follow master's arithmetic for config/layout.lua's settings (main window on the left, new windows at
-- the bottom of the stack): another orientation would show them wrong, though the window would still go there.
--
-- A tiled window dragged by its title bar is floated by Hyprland for the drag and tiled again where it's let go:
-- floated again here when it's let go in the middle, at the size it takes as the drag starts: the one it last floated
-- at, or the floating size (SUPER + SHIFT + F's). A window floated here is one you floated: once every window of its
-- workspace is, the workspace floats (actions/wsmode.lua).
local cursor = require("lib.cursor")
local screen = require("lib.screen")
local wsmode = require("actions.wsmode")

local M = {}

M.EDGE = 32 -- px, the strip along an edge of the screen in which the cursor puts the window into the layout
M.INNER = 80 -- px, the same along an edge another screen touches
M.MIDDLE = 0.5 -- of the top edge's width, in its middle, that tiles
local GRAB = 60 -- px a window shrunk as the drag starts keeps past the cursor, so the cursor stays on it

-- general.gaps_in / gaps_out, { top, right, bottom, left }
local function gaps(name)
	local g = hl.get_config("general." .. name)
	if type(g) == "number" then
		return { top = g, right = g, bottom = g, left = g }
	end
	return g or { top = 0, right = 0, bottom = 0, left = 0 }
end

-- whether another of `all` touches the `side` ("left" or "right") of `s`
local function touches(s, side, all)
	for _, o in ipairs(all) do
		local edge = side == "left" and o.box.x + o.box.w == s.box.x or side == "right" and o.box.x == s.box.x + s.box.w
		if o ~= s and edge and o.box.y < s.box.y + s.box.h and s.box.y < o.box.y + o.box.h then
			return true
		end
	end
	return false
end

-- the strips of screen `s` (of `all`): { slot, x, y, w, h }, slot being "main", "first", "last" or "tile"
function M.zones(s, all)
	local box, room = s.box, s.room
	local left = touches(s, "left", all) and M.INNER or M.EDGE
	local right = touches(s, "right", all) and M.INNER or M.EDGE
	local rx = room.x + room.w - right
	local half = math.floor(room.h / 2)
	local margin = math.floor(room.w * (1 - M.MIDDLE) / 2)
	return {
		{ slot = "main", x = box.x, y = room.y, w = room.x + left - box.x, h = room.h },
		{ slot = "first", x = rx, y = room.y, w = box.x + box.w - rx, h = half },
		{ slot = "last", x = rx, y = room.y + half, w = box.x + box.w - rx, h = room.h - half },
		{ slot = "tile", x = room.x + margin, y = box.y, w = room.w - 2 * margin, h = room.y + M.EDGE - box.y },
	}
end

local function inside(pos, b)
	return pos.x >= b.x and pos.x < b.x + b.w and pos.y >= b.y and pos.y < b.y + b.h
end

-- the strip `pos` is in, with its screen: { slot, x, y, w, h, screen }, of `zones` (M.zones' of every screen, the
-- screen added); nil when none
local function zone_at(pos, zones)
	for _, z in ipairs(zones) do
		if inside(pos, z) then
			return z
		end
	end
	return nil
end

-- every screen's strips, as zone_at takes them
function M.strips(all)
	local out = {}
	for _, s in ipairs(all) do
		for _, z in ipairs(M.zones(s, all)) do
			z.screen = s
			out[#out + 1] = z
		end
	end
	return out
end

-- the slot `pos` is in, and its screen; nil when none (for the tests)
function M.zone_at(pos, all)
	local z = zone_at(pos, M.strips(all))
	if z then
		return z.slot, z.screen
	end
	return nil
end

-- the part of screen `s` windows are laid out in: its room, gaps_out taken off. `c` as M.place takes it
local function area(s, c)
	local gout = c.gout
	return {
		x = s.room.x + gout.left,
		y = s.room.y + gout.top,
		w = s.room.w - gout.left - gout.right,
		h = s.room.h - gout.top - gout.bottom,
	}
end

-- `box`, a part of area `a`, as a window shows in it: gaps_in `gin` taken off its sides inside `a`, rounded
local function inset(a, box, gin)
	local x, y, w, h = box.x, box.y, box.w, box.h
	if x > a.x then
		x, w = x + gin.left, w - gin.left
	end
	if x + w < a.x + a.w - 0.5 then
		w = w - gin.right
	end
	if y > a.y then
		y, h = y + gin.top, h - gin.top
	end
	if y + h < a.y + a.h - 0.5 then
		h = h - gin.bottom
	end
	return { x = math.floor(x + 0.5), y = math.floor(y + 0.5), w = math.floor(w + 0.5), h = math.floor(h + 0.5) }
end

-- where a window put in `slot` on screen `s` would be: master's place for it among `windows` (the tiled ones, in
-- order, without it), its border and title bar in, gaps_in taken off its inner sides. `c`: { mfact, gin, gout,
-- border }. With no stack yet to show the split, the main window's own share tells it (SUPER + R changes it, and the
-- next main window keeps it); mfact when it can't be read
function M.place(s, slot, windows, c)
	local a = area(s, c)
	local function shown(box)
		return inset(a, box, c.gin)
	end
	local n = #windows
	if n == 0 then
		return shown(a) -- alone: the whole of it
	end
	-- the split: right of the main window and its gap, or mfact while it's alone
	local split
	if n >= 2 then
		local m = windows[1]
		split = m.at.x + m.size.x + c.border + c.gin.right
	else
		local node = windows[1].layout
		split = a.x + a.w * (type(node) == "table" and node.perc_master or c.mfact)
	end
	if slot == "main" then
		return shown({ x = a.x, y = a.y, w = split - a.x, h = a.h })
	end
	local rows = n -- the stack once it's in: the n - 1 there, and it
	local row = slot == "first" and 1 or rows
	local h = a.h / rows
	return shown({ x = split, y = a.y + h * (row - 1), w = a.x + a.w - split, h = h })
end

-- where a window let go in `slot` on screen `s` of a floating workspace floats, as M.place gives it: the left half
-- for the left edge, the right half for the right one, the whole of the room for the top
function M.half(s, slot, c)
	local a = area(s, c)
	local half = a.w / 2
	if slot == "main" then
		return inset(a, { x = a.x, y = a.y, w = half, h = a.h }, c.gin)
	elseif slot == "tile" then
		return inset(a, a, c.gin)
	end
	return inset(a, { x = a.x + half, y = a.y, w = a.w - half, h = a.h }, c.gin)
end

-- whether the drag `d` of `w` is this module's: all but the pinned popout and a tiled window dragged with SUPER
local function ours(w, d)
	return w ~= nil and not w.pinned and not (d.tiled and d.super)
end

-- what the drag `d` of `w` reads once: d.screens, d.zones (each with its workspace and the place it would give)
local function prepare(w, d)
	if d.zones ~= nil then
		return
	end
	local c = {
		mfact = tonumber(hl.get_config("master.mfact")) or 0.5,
		gin = gaps("gaps_in"),
		gout = gaps("gaps_out"),
		border = hl.get_config("general.border_size") or 0,
	}
	d.screens = screen.all()
	d.zones = M.strips(d.screens)
	local tiled = {} -- workspace id -> its tiled windows, but `w`
	local floats = {} -- workspace id -> whether it floats (the window lifted for the drag counted tiled)
	for _, z in ipairs(d.zones) do
		local ws = z.screen.monitor.active_workspace
		if ws ~= nil and ws.id ~= nil then
			if tiled[ws.id] == nil then
				local _, t = wsmode.windows(ws.id, w.address)
				tiled[ws.id] = t
			end
			z.workspace = ws.id
			if floats[ws.id] == nil then
				floats[ws.id] = wsmode.floats(ws.id)
			end
			z.float = floats[ws.id]
			z.place = z.float and M.half(z.screen, z.slot, c) or M.place(z.screen, z.slot, tiled[ws.id], c)
		end
	end
end

-- the strip `w` would go to let go at `pos`, nil when none
local function target(w, pos, d)
	if pos == nil or not ours(w, d) then
		return nil
	end
	prepare(w, d)
	local z = zone_at(pos, d.zones)
	return z and z.workspace and z
end

local shown_box = nil -- what was last told, as text

local function tell(box)
	local text = box and ("%d,%d,%d,%d"):format(box.x, box.y, box.w, box.h) or "none"
	if text ~= shown_box then
		shown_box = text
		hl.dispatch(hl.dsp.event("snap," .. text))
	end
end

-- the drag `d` of `w` is at `pos`. At its first step, a window out of the layout takes the size it last floated at
-- (the floating size when it has none) from its top left corner: the drag keeps that corner where it is from the
-- cursor, so no smaller than where it's held
function M.move(w, pos, d)
	if not ours(w, d) then
		return
	end
	if not d.started then
		d.started = true
		prepare(w, d)
		local size = nil
		local s = d.tiled and w.floating and screen.around(w)
		if s then
			size = wsmode.spot(w, s).size
		end
		if size then
			local at = w.at
			screen.place(w, at, {
				x = math.max(size.x, pos.x - at.x + GRAB),
				y = math.max(size.y, pos.y - at.y + GRAB),
			})
		end
	end
	local z = target(w, pos, d)
	tell(z and z.place)
end

-- `w`, tiled on workspace `id`, to `slot` of master's order, swapped along (it's focused: the messages act on the
-- focused window)
local function walk(w, id, slot)
	local _, order = wsmode.windows(id)
	local at = nil
	for i, o in ipairs(order) do
		if o.address == w.address then
			at = i
		end
	end
	if at == nil then
		return
	end
	local to = (slot == "main" and 1) or (slot == "first" and math.min(2, #order)) or #order
	if to == 1 then
		if at ~= 1 then
			hl.dispatch(hl.dsp.layout("swapwithmaster"))
		end
		return
	end
	for _ = 1, math.abs(at - to) do
		hl.dispatch(hl.dsp.layout(at > to and "swapprev noloop" or "swapnext noloop"))
	end
end

-- `w` let go at `pos`, the drag `d` over: `d.box` where it was last seen, `d.tiled` whether Hyprland took it out of
-- the layout for the drag, `d.super` whether SUPER was held as it began
function M.drop(w, pos, d)
	local z = target(w, pos, d)
	tell(nil)
	if pos == nil or not ours(w, d) then
		return
	end
	if z ~= nil and z.float then
		-- on a floating workspace: floating in the half, or the whole room, the preview showed (its frame in it)
		local side, top = screen.frame()
		local b = z.place
		cursor.still(function()
			if w.workspace == nil or w.workspace.id ~= z.workspace then
				hl.dispatch(hl.dsp.window.move({ workspace = z.workspace, window = w }))
			end
		end)
		wsmode.float(w, { x = b.x + side, y = b.y + top }, { x = b.w - 2 * side, y = b.h - top - side })
		return
	end
	if z ~= nil then
		-- into the layout: Hyprland put back one it took out, a floating one goes to the bottom of the stack, remembered
		-- where it was before the drag (wsmode.lua: floated again, it goes back there)
		if w.floating and not d.tiled then
			if d.at ~= nil then
				wsmode.remember(w, { at = d.at, size = d.size })
			end
			hl.dispatch(hl.dsp.window.float({ window = w, action = "disable" }))
		end
		if w.floating then
			return
		end
		-- the strip's workspace: Hyprland gives a window let go to the screen most of it is on, the other one when
		-- it's held near the edge two screens share. Moved, it's focused there, at the bottom of the stack.
		-- Hyprland puts the cursor on a window it moves or swaps: not while the cursor is what let it go
		cursor.still(function()
			if w.workspace == nil or w.workspace.id ~= z.workspace then
				hl.dispatch(hl.dsp.window.move({ workspace = z.workspace, window = w }))
			end
			walk(w, z.workspace, z.slot)
		end)
		return
	end
	if d.tiled and not w.floating then
		for _, s in ipairs(d.screens) do
			if inside(pos, { x = s.box.x, y = s.box.y, w = s.box.w, h = s.room.y - s.box.y }) then
				return -- on the bar: to a workspace, as it was
			end
		end
		wsmode.float(w, d.box.at, d.box.size)
	end
end

-- the drag ended some other way
function M.cancel()
	tell(nil)
end

return M
