-- The screens, in layout pixels (a mode's pixels over its scale, width and height swapped when the screen is turned
-- a quarter), and putting a floating window on one.
local M = {}

-- the size of monitor `m`
local function size(m)
	local w, h = m.width / m.scale, m.height / m.scale
	if m.transform % 2 == 1 then
		w, h = h, w
	end
	return w, h
end

-- monitor `m` as { monitor, box (the whole screen), room (without the bar and the dock) }
function M.of(m)
	local w, h = size(m)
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

-- the screen showing workspace `id`; `w`'s, or the focused one, when none does. Nil when there's no screen
function M.showing(id, w)
	for _, m in ipairs(hl.get_monitors()) do
		if m.active_workspace ~= nil and m.active_workspace.id == id then
			return M.of(m)
		end
	end
	local m = (w and w.monitor) or hl.get_active_monitor()
	return m and M.of(m)
end

-- `f` of the screen `w` is on (the focused one without it), each way. Nil when there's no screen
function M.fraction(w, f)
	local m = (w and w.monitor) or hl.get_active_monitor()
	if m == nil then
		return nil
	end
	local x, y = size(m)
	return { x = math.floor(x * f + 0.5), y = math.floor(y * f + 0.5) }
end

-- floating `w` at size `wh`, its top left corner at `at`. (A resize keeps the middle of the window: moved after)
function M.place(w, at, wh)
	hl.dispatch(hl.dsp.window.resize({ x = wh.x, y = wh.y, window = w }))
	hl.dispatch(hl.dsp.window.move({ x = math.floor(at.x + 0.5), y = math.floor(at.y + 0.5), window = w }))
end

return M
