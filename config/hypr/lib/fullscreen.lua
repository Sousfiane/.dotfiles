-- Takes `w` out of fullscreen. True when it was in it (a maximized window isn't).
local function leave(w)
	if w.fullscreen < 2 then
		return false
	end
	hl.dispatch(hl.dsp.window.fullscreen({ window = w, action = "unset" }))
	return true
end

return { leave = leave }
