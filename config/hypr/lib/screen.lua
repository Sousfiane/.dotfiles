-- The screens, in layout pixels (a mode's pixels over its scale, width and height swapped when the screen is turned
-- a quarter), and putting a floating window on one.
local M = {}

-- monitor `m` as { monitor, box (the whole screen), room (without the bar and the dock) }
function M.of(m)
	local w, h = m.width / m.scale, m.height / m.scale
	if m.transform % 2 == 1 then
		w, h = h, w
	end
	local r = m.reserved
	return {
		monitor = m,
		box = { x = m.x, y = m.y, w = w, h = h },
		room = { x = m.x + r.left, y = m.y + r.top, w = w - r.left - r.right, h = h - r.top - r.bottom },
	}
end

-- every screen, as M.of gives it
function M.all()
	local out = {}
	for _, m in ipairs(hl.get_monitors()) do
		out[#out + 1] = M.of(m)
	end
	return out
end

-- the screen `w` is on, the focused one without it. Nil when there's no screen
function M.around(w)
	local m = (w and w.monitor) or hl.get_active_monitor()
	return m and M.of(m)
end

-- the screen point `p` is on, nil when it's on none
function M.under(p)
	for _, s in ipairs(M.all()) do
		local b = s.box
		if p.x >= b.x and p.x < b.x + b.w and p.y >= b.y and p.y < b.y + b.h then
			return s
		end
	end
	return nil
end

-- the screen showing workspace `id`; `w`'s, or the focused one, when none does. Nil when there's no screen
function M.showing(id, w)
	for _, s in ipairs(M.all()) do
		local ws = s.monitor.active_workspace
		if ws ~= nil and ws.id == id then
			return s
		end
	end
	return M.around(w)
end

-- `f` of screen `s`, each way
function M.part(s, f)
	return { x = math.floor(s.box.w * f + 0.5), y = math.floor(s.box.h * f + 0.5) }
end

-- the top left corner of a window of size `wh` centred in screen `s`'s room
function M.centred(s, wh)
	return { x = s.room.x + (s.room.w - wh.x) / 2, y = s.room.y + (s.room.h - wh.y) / 2 }
end

-- `f` of the screen `w` is on (the focused one without it), each way. Nil when there's no screen
function M.fraction(w, f)
	local s = M.around(w)
	return s and M.part(s, f)
end

-- px a window's frame takes outside its box: its border each side, and its title bar on top (hyprbars, when loaded)
function M.frame()
	local border = tonumber(hl.get_config("general.border_size")) or 0
	local ok, bar = pcall(hl.get_config, "plugin.hyprbars.bar_height")
	return border, border + (ok and tonumber(bar) or 0)
end

-- the top left corner `at` moved so a window of size `wh` there is in screen `s`'s room, its frame too: not under
-- the bar or the dock, nor past an edge. One too big for it keeps its title bar and left side in
function M.fit(s, at, wh)
	local r = s.room
	local side, top = M.frame()
	return {
		x = math.max(r.x + side, math.min(at.x, r.x + r.w - side - wh.x)),
		y = math.max(r.y + top, math.min(at.y, r.y + r.h - side - wh.y)),
	}
end

-- whether a window of size `wh` fits in screen `s`'s room, its frame too
function M.fits(s, wh)
	local side, top = M.frame()
	return wh.x <= s.room.w - 2 * side and wh.y <= s.room.h - top - side
end

-- floating `w` at size `wh`, its top left corner at `at`. (A resize keeps the middle of the window: moved after)
function M.place(w, at, wh)
	hl.dispatch(hl.dsp.window.resize({ x = wh.x, y = wh.y, window = w }))
	hl.dispatch(hl.dsp.window.move({ x = math.floor(at.x + 0.5), y = math.floor(at.y + 0.5), window = w }))
end

return M
