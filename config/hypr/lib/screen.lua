-- `f` of the screen `w` is on (the focused one without it), each way, in layout pixels: a mode's pixels over its scale,
-- width and height swapped when the screen is turned a quarter. Nil when there's no screen.
local function fraction(w, f)
	local m = (w and w.monitor) or hl.get_active_monitor()
	if m == nil then
		return nil
	end
	local x, y = m.width / m.scale, m.height / m.scale
	if m.transform % 2 == 1 then
		x, y = y, x
	end
	return { x = math.floor(x * f + 0.5), y = math.floor(y * f + 0.5) }
end

-- floats `w` (it may already), sized `f` of its screen each way, and centres it
local function place(w, f)
	hl.dispatch(hl.dsp.window.float({ window = w, action = "enable" }))
	local size = fraction(w, f)
	if size then
		hl.dispatch(hl.dsp.window.resize({ x = size.x, y = size.y, window = w }))
	end
	hl.dispatch(hl.dsp.window.center({ window = w }))
end

return { fraction = fraction, place = place }
