-- Puts a window at an exact place of a strip, for Quickshell's overview (services/desktop/Overview.qml): in a column of its own
-- beside another window's, or in that window's column, over or under it. The scrolling layout only does this to the
-- focused window, so the focus goes there and back, with the cursor left where it is. Quickshell gives up the keyboard
-- meanwhile: Hyprland refuses to focus windows while a layer has it.
local M = {}

-- the tiled windows sharing a window's left edge, top to bottom: its column (Hyprland doesn't report columns)
local function column(w)
	local list = {}
	for _, o in ipairs(hl.get_windows({ workspace = w.workspace, floating = false, mapped = true })) do
		if o.at.x == w.at.x then
			list[#list + 1] = o
		end
	end
	table.sort(list, function(a, b)
		return a.at.y < b.at.y
	end)
	return list
end

local function index(list, w)
	for i, o in ipairs(list) do
		if o.address == w.address then
			return i
		end
	end
end

-- how many columns right of `t`'s the column of `w` is
local function distance(w, t)
	local xs, seen = {}, {}
	for _, o in ipairs(hl.get_windows({ workspace = t.workspace, floating = false, mapped = true })) do
		if not seen[o.at.x] then
			seen[o.at.x] = true
			xs[#xs + 1] = o.at.x
		end
	end
	table.sort(xs)
	local function at(x)
		for i, v in ipairs(xs) do
			if v == x then
				return i
			end
		end
	end
	return at(w.at.x) - at(t.at.x)
end

local function focus(w)
	hl.dispatch(hl.dsp.focus({ window = w }))
end

local function layout(message)
	hl.dispatch(hl.dsp.layout(message))
end

-- `w` up or down its column until it's right over or under `t`
local function reorder(w, t, over)
	for _ = 1, 20 do
		local list = column(w)
		local at, wanted = index(list, w), index(list, t)
		if at == nil or wanted == nil then
			return
		end
		wanted = wanted + (over and -1 or 1)
		if at == wanted then
			return
		end
		hl.dispatch(hl.dsp.window.move({ direction = at > wanted and "up" or "down", window = w }))
	end
end

local function put(w, t, where)
	local stacked = where == "above" or where == "below"
	if stacked and w.workspace.id == t.workspace.id and index(column(t), w) ~= nil then
		reorder(w, t, where == "above")
		return
	end
	focus(t)
	if w.floating then
		hl.dispatch(hl.dsp.window.float({ window = w, action = "disable" }))
	end
	if w.workspace.id ~= t.workspace.id then
		-- it comes in right after the focused column
		hl.dispatch(hl.dsp.window.move({ workspace = t.workspace, window = w, follow = false }))
	end
	focus(w)
	if #column(w) > 1 then
		layout("promote")
	end
	local wanted = where == "left" and -1 or 1
	for _ = 1, 50 do
		local d = distance(w, t)
		if d == wanted then
			break
		end
		layout(d > wanted and "swapcol l" or "swapcol r")
	end
	if stacked then
		layout("consume_or_expel prev")
		reorder(w, t, where == "above")
	end
end

-- window `address` `where` ("left", "right", "above", "below") window `target`
function M.place(address, target, where)
	local w, t = hl.get_window("address:" .. address), hl.get_window("address:" .. target)
	if w == nil or t == nil or w.address == t.address or t.floating or w.fullscreen > 0 or t.fullscreen > 0 then
		return
	end
	local window, workspace, shown = hl.get_active_window(), hl.get_active_workspace(), {}
	for _, m in ipairs(hl.get_monitors()) do
		shown[#shown + 1] = { monitor = m.name, id = m.active_workspace and m.active_workspace.id }
	end
	local warps = hl.get_config("cursor.no_warps")
	hl.config({ cursor = { no_warps = true } })

	put(w, t, where)

	-- back to what was shown, and to the window in front if it's still there
	for _, s in ipairs(shown) do
		local m = hl.get_monitor(s.monitor)
		if m ~= nil and s.id ~= nil and m.active_workspace.id ~= s.id then
			hl.dispatch(hl.dsp.focus({ workspace = s.id }))
		end
	end
	if workspace ~= nil and hl.get_active_workspace().id ~= workspace.id then
		hl.dispatch(hl.dsp.focus({ workspace = workspace.id }))
	end
	if window ~= nil and window.mapped and window.workspace.id == hl.get_active_workspace().id then
		focus(window)
	end
	hl.config({ cursor = { no_warps = warps == true } })
end

return M
