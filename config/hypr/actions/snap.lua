-- What a window dragged by the mouse becomes, told by actions/windrag.lua as the drag goes:
--   a tiled window dragged by its title bar comes out of the layout and floats where it's let go (Hyprland floats it
--   for the drag and tiles it again at the end: floated again here). Dragged with SUPER held, it stays in the layout,
--   moved where it's let go, as Hyprland does.
--   a floating window, or one coming out, let go at the left or right edge of its screen snaps to half of it, as on
--   Windows and macOS. Along the edge, the cursor picks which:
--     the top quarter of the edge      the top quarter of the screen on that side
--     the bottom quarter               the bottom quarter
--     in between                       the half
--   The top edge is the bar's: a window let go on it goes to a workspace (windrag.lua), never snaps nor floats.
--   A snapped window dragged away takes back the size it had before, as the drag starts; one coming out of the layout
--   takes the floating size (SUPER + SHIFT + F's) instead of its tile's.
-- The boxes are the tiled layout's, its gaps and all, so a snapped window lines up as a tiled one would. The box a
-- window would take is told to Quickshell, which draws it under the window (quickshell/services/windows/Snap.qml):
-- "snap,X,Y,W,H" (layout coordinates), "snap,none".
-- A window floated here is one you floated: its workspace is floating (actions/wsmode.lua).
local floating = require("actions.floating")
local screen = require("lib.screen")
local wsmode = require("actions.wsmode")

local M = {}

M.EDGE = 32 -- px from the screen's edge, in which the cursor snaps
M.CORNER = 0.25 -- of the edge's height, at its top and at its bottom, for a quarter
local GRAB = 60 -- px a restored window keeps right of the cursor, so the cursor stays on its title bar

-- address -> { before = { x, y }, snapped = { x, y } }: a snapped window's size before, and the size it snapped to
-- (resized by hand since, it's no longer snapped)
local snapped = {}

-- general.gaps_in / gaps_out, { top, right, bottom, left }
local function gaps(name)
	local g = hl.get_config("general." .. name)
	if type(g) == "number" then
		return { top = g, right = g, bottom = g, left = g }
	end
	return g or { top = 0, right = 0, bottom = 0, left = 0 }
end

-- the room of the screen `pos` is on: its box without the bar and the dock (reserved), in layout pixels. Also
-- whether `pos` is on the bar
local function room_at(pos)
	for _, m in ipairs(hl.get_monitors()) do
		local w, h = m.width / m.scale, m.height / m.scale
		if m.transform % 2 == 1 then
			w, h = h, w
		end
		if pos.x >= m.x and pos.x < m.x + w and pos.y >= m.y and pos.y < m.y + h then
			local r = m.reserved
			local room = { x = m.x + r.left, y = m.y + r.top, w = w - r.left - r.right, h = h - r.top - r.bottom }
			return room, pos.y < room.y
		end
	end
	return nil, false
end

-- where `pos` snaps in `room`: "left", "right", "topleft", "bottomleft", "topright", "bottomright", or nil
function M.zone(room, pos)
	if pos.y < room.y or pos.y >= room.y + room.h then
		return nil -- on the bar or the dock
	end
	local side = (pos.x < room.x + M.EDGE and "left") or (pos.x >= room.x + room.w - M.EDGE and "right") or nil
	if side == nil then
		return nil
	end
	local along = (pos.y - room.y) / room.h
	if along < M.CORNER then
		return "top" .. side
	elseif along > 1 - M.CORNER then
		return "bottom" .. side
	end
	return side
end

-- the box of `zone` in `room`, as the tiled layout would place a window there: the room less gaps_out, halved with
-- gaps_in between the halves (and between the quarters)
function M.box(room, zone, gin, gout)
	local x, y = room.x + gout.left, room.y + gout.top
	local w, h = room.w - gout.left - gout.right, room.h - gout.top - gout.bottom
	local half = w / 2
	if zone:find("left") then
		w = half - gin.right
	else
		x, w = x + half + gin.left, half - gin.left
	end
	if zone:find("^top") then
		h = h / 2 - gin.bottom
	elseif zone:find("^bottom") then
		y, h = y + h / 2 + gin.top, h / 2 - gin.top
	end
	return { x = math.floor(x + 0.5), y = math.floor(y + 0.5), w = math.floor(w + 0.5), h = math.floor(h + 0.5) }
end

-- whether the window of drag `d` floats once let go: all but a tiled one dragged with SUPER
local function floats(w, d)
	return not w.pinned and not (d.tiled and d.super)
end

-- the box `w`, let go at `pos`, snaps to; nil when none
local function target(w, pos, d)
	if w == nil or pos == nil or not floats(w, d) then
		return nil
	end
	local room = room_at(pos)
	local zone = room and M.zone(room, pos)
	return zone and M.box(room, zone, gaps("gaps_in"), gaps("gaps_out"))
end

-- the window's own box in a layout box: the border is drawn round the window and the title bar over it
-- (config/plugins.lua), both inside the box, as a tiled window's are. The bar is 0 without the plugin, whose setting
-- is then an error
local function inside(box)
	local b = hl.get_config("general.border_size") or 0
	local ok, bar = pcall(hl.get_config, "plugin.hyprbars.bar_height")
	bar = ok and tonumber(bar) or 0
	return { x = box.x + b, y = box.y + b + bar }, { x = box.w - 2 * b, y = box.h - 2 * b - bar }
end

local shown = nil -- the box last told, as text

local function tell(box)
	local text = box and ("%d,%d,%d,%d"):format(box.x, box.y, box.w, box.h) or "none"
	if text ~= shown then
		shown = text
		hl.dispatch(hl.dsp.event("snap," .. text))
	end
end

-- `w` floating at `at` and `size`: its own box, without the border and the title bar
local function put(w, at, size)
	hl.dispatch(hl.dsp.window.resize({ x = size.x, y = size.y, window = w }))
	hl.dispatch(hl.dsp.window.move({ x = at.x, y = at.y, window = w }))
end

-- `w`, held at `pos`, resized to `size` from its top left corner: the drag keeps that corner where it is from the
-- cursor, so no smaller than where it's held, the cursor kept on it. (A resize keeps the middle: moved back after)
local function shrink(w, pos, size)
	local at = w.at
	local held = { x = pos.x - at.x, y = pos.y - at.y }
	put(w, at, { x = math.max(size.x, held.x + GRAB), y = math.max(size.y, held.y + GRAB) })
end

-- the drag `d` of `w` is at `pos`. Its first step: a window out of the layout takes the floating size, a snapped one
-- the size it had before
function M.move(w, pos, d)
	if not d.sized and w.floating then
		d.sized = true
		local s = snapped[w.address]
		snapped[w.address] = nil
		if d.tiled and floats(w, d) then
			local size = screen.fraction(w, floating.fraction)
			if size ~= nil then
				shrink(w, pos, size)
			end
		elseif s ~= nil and w.size.x == s.snapped.x and w.size.y == s.snapped.y then
			shrink(w, pos, s.before)
		end
	end
	tell(target(w, pos, d))
end

-- `w` let go at `pos`, the drag `d` over: `d.box` where it was last seen, `d.tiled` whether Hyprland took it out of
-- the layout for the drag, `d.super` whether SUPER was held as it began
function M.drop(w, pos, d)
	local box = target(w, pos, d)
	tell(nil)
	if pos == nil or not floats(w, d) then
		return
	end
	local _, on_bar = room_at(pos)
	if d.tiled then
		if on_bar or w.floating then
			return -- to a workspace (or a group took it): as it was
		end
		hl.dispatch(hl.dsp.window.float({ window = w, action = "enable" }))
		put(w, d.box.at, d.box.size)
		wsmode.mark(w, true)
	elseif not w.floating then
		return
	end
	if box ~= nil then
		local at, size = inside(box)
		snapped[w.address] = { before = d.box.size, snapped = size }
		put(w, at, size)
	end
end

-- the drag ended some other way
function M.cancel()
	tell(nil)
end

hl.on("window.close", function(w)
	if w ~= nil then
		snapped[w.address] = nil
	end
end)

return M
