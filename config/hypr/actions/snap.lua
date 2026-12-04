-- What a window dragged by the mouse becomes, told by actions/windrag.lua as the drag goes. The edges of the screen
-- put it into the tiled layout (master: a main window on the left, the stack on the right), the middle leaves it
-- floating:
--   the left edge                         the main window; the one it replaces goes into the stack
--   the right edge, its upper half        the top of the stack
--   the right edge, its lower half        the bottom of the stack
--   the top edge, its middle half         tiled where a new window goes: the bottom of the stack
--   anywhere else                         floating where it's let go (a tiled window comes out of the layout)
-- The top edge's ends are the bar's: a window let go there goes to a workspace (windrag.lua), and is left as it was.
-- A tiled window dragged with SUPER held is moved within the layout by Hyprland itself, none of this.
--
-- The strip of an edge is EDGE px wide, INNER where the screen touches another one: the cursor doesn't stop at that
-- edge, it goes on to the next screen. As the drag starts, the strips are told to Quickshell, which shows them
-- faintly ("snapzones,X,Y,W,H,..." in layout coordinates, "snapzones,none"), and so is the place the window would
-- take, worked out from the tiled windows as master would place it ("snap,X,Y,W,H", "snap,none"): both drawn by
-- quickshell/modules/workspaces/SnapPreview.qml.
--
-- A tiled window dragged by its title bar is floated by Hyprland for the drag and tiled again where it's let go:
-- floated again here when it's let go in the middle, at the floating size (SUPER + SHIFT + F's), the size it takes
-- as the drag starts. A window floated here is one you floated: its workspace is floating (actions/wsmode.lua).
local floating = require("actions.floating")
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

-- the border round a window (its title bar is inside the box master gives it, as the border is)
local function border()
	return hl.get_config("general.border_size") or 0
end

-- the screens: { monitor, box (the whole screen), room (without the bar and the dock) }, in layout pixels
function M.screens()
	local out = {}
	for _, m in ipairs(hl.get_monitors()) do
		local w, h = m.width / m.scale, m.height / m.scale
		if m.transform % 2 == 1 then
			w, h = h, w
		end
		local r = m.reserved
		out[#out + 1] = {
			monitor = m,
			box = { x = m.x, y = m.y, w = w, h = h },
			room = { x = m.x + r.left, y = m.y + r.top, w = w - r.left - r.right, h = h - r.top - r.bottom },
		}
	end
	return out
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

-- the slot `pos` is in, and its screen; nil when none
function M.zone_at(pos, all)
	for _, s in ipairs(all) do
		for _, z in ipairs(M.zones(s, all)) do
			if pos.x >= z.x and pos.x < z.x + z.w and pos.y >= z.y and pos.y < z.y + z.h then
				return z.slot, s
			end
		end
	end
	return nil
end

-- the tiled windows of workspace `id` in master's order: the main window, then the stack from the top. `but`: an
-- address left out (the dragged window)
local function tiled(id, but)
	local out = {}
	for _, w in ipairs(hl.get_windows({ workspace = tostring(id), mapped = true })) do
		if not w.floating and not w.pinned and w.address ~= but then
			out[#out + 1] = w
		end
	end
	table.sort(out, function(a, b)
		if a.at.x ~= b.at.x then
			return a.at.x < b.at.x
		end
		return a.at.y < b.at.y
	end)
	return out
end

-- where a window put in `slot` on screen `s` would be: master's place for it among `windows` (the tiled ones, in
-- order, without it), its border and title bar in, gaps_in taken off its inner sides. `mfact`: the main window's
-- share, when there's no stack yet to tell it
function M.place(s, slot, windows, mfact, gin, gout, b)
	local a = s.room
	a = {
		x = a.x + gout.left,
		y = a.y + gout.top,
		w = a.w - gout.left - gout.right,
		h = a.h - gout.top - gout.bottom,
	}
	local function shown(box)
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
	local n = #windows
	if n == 0 then
		return shown(a) -- alone: the whole of it
	end
	-- the split: right of the main window and its gap, or mfact while it's alone
	local split
	if n >= 2 then
		local m = windows[1]
		split = m.at.x + m.size.x + b + gin.right
	else
		split = a.x + a.w * mfact
	end
	if slot == "main" then
		return shown({ x = a.x, y = a.y, w = split - a.x, h = a.h })
	end
	local rows = n -- the stack once it's in: the n - 1 there, and it
	local row = slot == "first" and 1 or rows
	local h = a.h / rows
	return shown({ x = split, y = a.y + h * (row - 1), w = a.x + a.w - split, h = h })
end

-- whether the drag `d` of `w` is this module's: all but the pinned popout and a tiled window dragged with SUPER
local function ours(w, d)
	return w ~= nil and not w.pinned and not (d.tiled and d.super)
end

-- the slot `w` would go to let go at `pos`, its screen and the place it would take; nil when none
local function target(w, pos, d)
	if pos == nil or not ours(w, d) then
		return nil
	end
	local all = M.screens()
	local slot, s = M.zone_at(pos, all)
	local ws = s and s.monitor.active_workspace
	if slot == nil or ws == nil or ws.id == nil then
		return nil
	end
	local mfact = tonumber(hl.get_config("master.mfact")) or 0.5
	return slot, s, M.place(s, slot, tiled(ws.id, w.address), mfact, gaps("gaps_in"), gaps("gaps_out"), border())
end

local shown_box, shown_zones = nil, nil -- what was last told, as text

local function tell(box)
	local text = box and ("%d,%d,%d,%d"):format(box.x, box.y, box.w, box.h) or "none"
	if text ~= shown_box then
		shown_box = text
		hl.dispatch(hl.dsp.event("snap," .. text))
	end
end

-- the strips of every screen, or none
local function hint(on)
	local text = "none"
	if on then
		local parts, all = {}, M.screens()
		for _, s in ipairs(all) do
			for _, z in ipairs(M.zones(s, all)) do
				parts[#parts + 1] = ("%d,%d,%d,%d"):format(z.x, z.y, z.w, z.h)
			end
		end
		text = table.concat(parts, ",")
	end
	if text ~= shown_zones then
		shown_zones = text
		hl.dispatch(hl.dsp.event("snapzones," .. text))
	end
end

-- `w` floating at `at` and `size`. (A resize keeps the middle of the window: moved after)
local function put(w, at, size)
	hl.dispatch(hl.dsp.window.resize({ x = size.x, y = size.y, window = w }))
	hl.dispatch(hl.dsp.window.move({ x = at.x, y = at.y, window = w }))
end

-- the drag `d` of `w` is at `pos`. Its first step shows the strips, and a window out of the layout takes the floating
-- size from its top left corner: the drag keeps that corner where it is from the cursor, so no smaller than where
-- it's held
function M.move(w, pos, d)
	if not ours(w, d) then
		return
	end
	if not d.started then
		d.started = true
		hint(true)
		local size = d.tiled and w.floating and screen.fraction(w, floating.fraction)
		if size then
			local at = w.at
			put(w, at, {
				x = math.max(size.x, pos.x - at.x + GRAB),
				y = math.max(size.y, pos.y - at.y + GRAB),
			})
		end
	end
	local _, _, place = target(w, pos, d)
	tell(place)
end

-- `w`, tiled on workspace `id`, to `slot` of master's order, swapped along (it's focused: the messages act on the
-- focused window). Hyprland puts the cursor on a window it focuses by these: not while the cursor is what let it go
local function walk(w, id, slot)
	local order = tiled(id)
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
	local slot, s = target(w, pos, d)
	tell(nil)
	hint(false)
	if pos == nil or not ours(w, d) then
		return
	end
	if slot ~= nil then
		-- into the layout: Hyprland put back one it took out, a floating one goes to the bottom of the stack
		if w.floating and not d.tiled then
			hl.dispatch(hl.dsp.window.float({ window = w, action = "disable" }))
		end
		local ws = s.monitor.active_workspace
		if w.floating or ws == nil or ws.id == nil then
			return
		end
		-- the strip's workspace: Hyprland gives a window let go to the screen most of it is on, the other one when
		-- it's held near the edge two screens share. Moved, it's focused there, at the bottom of the stack
		local warps = hl.get_config("cursor.no_warps")
		hl.config({ cursor = { no_warps = true } })
		if w.workspace == nil or w.workspace.id ~= ws.id then
			hl.dispatch(hl.dsp.window.move({ workspace = ws.id, window = w }))
		end
		walk(w, ws.id, slot)
		hl.config({ cursor = { no_warps = warps == true } })
		return
	end
	if d.tiled and not w.floating then
		for _, sc in ipairs(M.screens()) do
			if pos.x >= sc.box.x and pos.x < sc.box.x + sc.box.w and pos.y >= sc.box.y and pos.y < sc.room.y then
				return -- on the bar: to a workspace, as it was
			end
		end
		hl.dispatch(hl.dsp.window.float({ window = w, action = "enable" }))
		put(w, d.box.at, d.box.size)
		wsmode.mark(w, true)
	end
end

-- the drag ended some other way
function M.cancel()
	tell(nil)
	hint(false)
end

return M
