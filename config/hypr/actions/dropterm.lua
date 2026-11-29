-- The drop-down terminal (SUPER + ², config/bindings.lua): one terminal that comes down from the top of the screen
-- you're on, over any workspace, and goes back up with the same key, its shell still running. It's a floating window on
-- a special workspace, so it's never a column of the strip.
local M = {}

M.class = "DropTerm" -- also Quickshell's Config.dropClass
local SPECIAL = "term"
local WIDTH, HEIGHT = 0.7, 0.5 -- of the screen

local function window()
	for _, w in ipairs(hl.get_windows({ class = M.class, mapped = true })) do
		return w
	end
end

-- top middle of the monitor in front, under the bar
local function place(w)
	local m = hl.get_active_monitor()
	if m == nil then
		return
	end
	local mw, mh = m.width / m.scale, m.height / m.scale
	if m.transform % 2 == 1 then
		mw, mh = mh, mw
	end
	local x, y = math.floor(mw * WIDTH), math.floor(mh * HEIGHT)
	hl.dispatch(hl.dsp.window.resize({ x = x, y = y, window = w }))
	hl.dispatch(hl.dsp.window.move({
		x = math.floor(m.x + (mw - x) / 2),
		y = math.floor(m.y + m.reserved.top),
		window = w,
	}))
end

function M.toggle()
	local w = window()
	if w == nil then
		-- the rule (config/rules.lua) puts it there
		hl.dispatch(hl.dsp.exec_cmd("uwsm-app -- xdg-terminal-exec --app-id=" .. M.class))
		return
	end
	hl.dispatch(hl.dsp.workspace.toggle_special(SPECIAL))
	local m = hl.get_active_monitor()
	if m ~= nil and m.active_special_workspace ~= nil then
		place(w)
	end
end

-- its first time: in place once it's there
hl.on("window.open", function(w)
	if w ~= nil and w.class == M.class then
		place(w)
	end
end)

return M
