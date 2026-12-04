-- A workspace's mode, one of two:
--   tile   its windows tiled, a main one and a stack (the master layout, config/layout.lua)
--   float  every window floats, as on macOS, each one grabbed and placed where you want; the ones that open on it
--          while it's on too. They're all the floating size (SUPER + SHIFT + F's), in a cascade centred on the
--          screen: each one a step down and right of the last, so every one shows a corner to grab.
-- Each workspace keeps its own, in ~/.local/state/hypr/wsmodes, so they outlive a reload and the session. A workspace
-- that isn't listed there is tiled.
-- Set from SUPER + CTRL + F (floating or not), config/binds/windows.lua, and the menu of the glyph after the workspace dots on the bar, which it tells each workspace's mode
-- (quickshell/services/windows/WsMode.qml). Pinned windows (the popout) are on every workspace: left as they are.
local floating = require("actions.floating")
local screen = require("lib.screen")
local state = require("lib.state")

local M = {}

local FILE = "wsmodes"
local STEP = 40 -- pixels between two windows of the cascade, each way

-- the workspaces that float, by id (the others are tiled)
local floats = {}

-- "tile" or "float"
function M.mode(id)
	return floats[id] and "float" or "tile"
end

local function save()
	local lines = {}
	for id in pairs(floats) do
		lines[#lines + 1] = id .. " float\n"
	end
	table.sort(lines)
	state.write(FILE, table.concat(lines))
end

-- other words than float: the full and half widths of the scrolling layout master replaced, tiled now
local function load()
	for line in (state.read(FILE) or ""):gmatch("[^\n]+") do
		local id = tonumber(line:match("^(%-?%d+) float$"))
		if id ~= nil then
			floats[id] = true
		end
	end
end

-- tells the bar the workspaces that float: "wsmode,<id>=float,..."
function M.announce()
	local out = {}
	for id in pairs(floats) do
		out[#out + 1] = id .. "=float"
	end
	hl.dispatch(hl.dsp.event("wsmode," .. table.concat(out, ",")))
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

-- the workspace `id` (the active one when nil) in `mode`: "tile" or "float"
function M.set(id, mode)
	local ws = workspace(id)
	if ws == nil or (mode ~= "tile" and mode ~= "float") or mode == M.mode(ws.id) then
		return
	end
	local all = windows(ws.id)
	if mode == "float" then
		floats[ws.id] = true
		for i, w in ipairs(all) do
			place(w, i - 1, #all)
		end
	else
		floats[ws.id] = nil
		for _, w in ipairs(all) do
			if w.floating then
				hl.dispatch(hl.dsp.window.float({ window = w, action = "disable" }))
			end
		end
	end
	save()
	M.announce()
end

-- SUPER + CTRL + F: floating, or tiled again
function M.toggle_float(id)
	local ws = workspace(id)
	if ws ~= nil then
		M.set(ws.id, M.mode(ws.id) == "float" and "tile" or "float")
	end
end

load()

hl.on("window.open", function(w)
	if w == nil or w.workspace == nil or w.floating then
		return
	end
	if floats[w.workspace.id] then
		-- a window opening on a floating workspace floats, the next step of the cascade
		local n = #windows(w.workspace.id) -- itself included: one step past the cascade of the others
		place(w, n - 1, math.max(n - 1, 1))
	end
end)

return M
