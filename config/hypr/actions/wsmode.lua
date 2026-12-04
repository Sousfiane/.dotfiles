-- A workspace's mode, one of three:
--   full   its columns take the whole screen (config/layout.lua's column_width)
--   half   they take half of it
--   float  every window floats, as on macOS, each one grabbed and placed where you want; the ones that open on it
--          while it's on too. They're all the floating size (SUPER + SHIFT + F's), in a cascade centred on the
--          screen: each one a step down and right of the last, so every one shows a corner to grab.
-- Each workspace keeps its own, in ~/.local/state/hypr/wsmodes, so they outlive a reload and the session. A workspace
-- that isn't listed there is full.
-- Set from SUPER + SHIFT + W (full / half) and SUPER + CTRL + F (floating or not), config/binds/windows.lua, and the
-- menu of the glyph after the workspace dots on the bar, which it tells each workspace's mode
-- (quickshell/services/windows/WsMode.qml). Pinned windows (the popout) are on every workspace: left as they are.
local floating = require("actions.floating")
local screen = require("lib.screen")
local state = require("lib.state")

local M = {}

local FILE = "wsmodes"
local WIDTH = { full = 1.0, half = 0.5 }
local STEP = 40 -- pixels between two windows of the cascade, each way

-- workspace id -> { tile = "full" | "half", float = true | nil }: the width it has when tiled, kept while it floats
local modes = {}

local function get(id)
	local m = modes[id]
	if m == nil then
		m = { tile = "full" }
		modes[id] = m
	end
	return m
end

-- "full", "half" or "float"
function M.mode(id)
	local m = modes[id]
	if m == nil then
		return "full"
	end
	return m.float and "float" or m.tile
end

local function save()
	local lines = {}
	for id in pairs(modes) do
		local mode = M.mode(id)
		if mode ~= "full" then
			lines[#lines + 1] = id .. " " .. mode .. "\n"
		end
	end
	table.sort(lines)
	state.write(FILE, table.concat(lines))
end

local function load()
	for line in (state.read(FILE) or ""):gmatch("[^\n]+") do
		local id, mode = line:match("^(%-?%d+) (%a+)$")
		id = tonumber(id)
		if id ~= nil and mode == "float" then
			get(id).float = true
		elseif id ~= nil and WIDTH[mode] ~= nil then
			get(id).tile = mode
		end
	end
end

-- tells the bar the workspaces that aren't full: "wsmode,<id>=<mode>,..."
function M.announce()
	local out = {}
	for id in pairs(modes) do
		local mode = M.mode(id)
		if mode ~= "full" then
			out[#out + 1] = id .. "=" .. mode
		end
	end
	hl.dispatch(hl.dsp.event("wsmode," .. table.concat(out, ",")))
end

-- new columns as wide as the active workspace's mode wants (the layout has one width for every workspace)
local function follow()
	local ws = hl.get_active_workspace()
	if ws ~= nil and ws.id ~= nil then
		hl.config({ scrolling = { column_width = WIDTH[get(ws.id).tile] } })
	end
end

-- `w` floating at the floating size, `i` steps along a cascade of `n` (from 0), the cascade centred in the room its
-- screen leaves free (without the bar and the dock)
local function place(w, i, n)
	local m, size = w.monitor, screen.fraction(w, floating.fraction)
	hl.dispatch(hl.dsp.window.float({ window = w, action = "enable" }))
	if m == nil or size == nil then
		return
	end
	local r = m.reserved
	local room_w = m.width / m.scale - r.left - r.right
	local room_h = m.height / m.scale - r.top - r.bottom
	local off = (i - (n - 1) / 2) * STEP
	hl.dispatch(hl.dsp.window.resize({ x = size.x, y = size.y, window = w }))
	hl.dispatch(hl.dsp.window.move({
		x = math.floor(m.x + r.left + (room_w - size.x) / 2 + off),
		y = math.floor(m.y + r.top + (room_h - size.y) / 2 + off),
		window = w,
	}))
end

local function windows(id)
	local out = {}
	for _, w in ipairs(hl.get_windows({ workspace = tostring(id), mapped = true })) do
		if not w.pinned then
			out[#out + 1] = w
		end
	end
	return out
end

-- `id`: a workspace (the bar's menu), the active one without it
local function workspace(id)
	local ws = type(id) == "number" and hl.get_workspace(tostring(id)) or hl.get_active_workspace()
	if ws == nil or ws.id == nil then
		return nil
	end
	return ws
end

-- the workspace `id` (the active one when nil) in `mode`: "full", "half" or "float"
function M.set(id, mode)
	local ws = workspace(id)
	if ws == nil or (mode ~= "float" and WIDTH[mode] == nil) then
		return
	end
	local m = get(ws.id)
	local all = windows(ws.id)
	if mode == "float" then
		if not m.float then
			m.float = true
			for i, w in ipairs(all) do
				place(w, i - 1, #all)
			end
		end
	else
		local was_float = m.float
		m.float, m.tile = nil, mode
		if was_float then
			for _, w in ipairs(all) do
				if w.floating then
					hl.dispatch(hl.dsp.window.float({ window = w, action = "disable" }))
				end
			end
		end
		-- the columns resized where they are, which only the shown workspace can be: the menu of another screen's bar
		-- goes to its workspace. Resizing them moves the strip off the window you were on: focused again, it's
		-- brought back into view
		local active = hl.get_active_workspace()
		if active == nil or active.id ~= ws.id then
			hl.dispatch(hl.dsp.focus({ workspace = ws.id }))
		end
		local window = hl.get_active_window()
		hl.dispatch(hl.dsp.layout("colresize all " .. WIDTH[mode]))
		if window ~= nil then
			hl.dispatch(hl.dsp.focus({ window = window }))
		end
	end
	save()
	follow()
	M.announce()
end

-- SUPER + SHIFT + W: full or half; a floating workspace goes back to the width it had
function M.toggle_width(id)
	local ws = workspace(id)
	if ws ~= nil then
		local m = get(ws.id)
		if m.float then
			M.set(ws.id, m.tile)
		else
			M.set(ws.id, m.tile == "full" and "half" or "full")
		end
	end
end

-- SUPER + CTRL + F: floating, or back to the width it had
function M.toggle_float(id)
	local ws = workspace(id)
	if ws ~= nil then
		local m = get(ws.id)
		M.set(ws.id, m.float and m.tile or "float")
	end
end

load()
follow()

hl.on("workspace.active", follow)

hl.on("window.open", function(w)
	if w == nil or w.workspace == nil or w.floating then
		return
	end
	local m = modes[w.workspace.id]
	if m ~= nil and m.float then
		-- a window opening on a floating workspace floats, the next step of the cascade
		local n = #windows(w.workspace.id) -- itself included: one step past the cascade of the others
		place(w, n - 1, math.max(n - 1, 1))
	end
end)

return M
