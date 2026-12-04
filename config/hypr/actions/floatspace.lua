-- Floating workspace: every window of the workspace floats, as on macOS, each one grabbed and placed where you want;
-- the ones that open on it while it's on too. Toggled again, they go back to the strip.
-- They're all the floating size (SUPER + SHIFT + F's), in a cascade centred on the screen: each one a step down and
-- right of the last, so every one shows a corner to grab.
-- Toggled from SUPER + CTRL + F (config/binds/windows.lua) and the switch after the workspace dots on the bar, which
-- it tells which workspaces are floating (quickshell/services/windows/FloatSpace.qml). Pinned windows (the popout)
-- are on every workspace: left as they are.
local floating = require("actions.floating")
local screen = require("lib.screen")

local M = {}

local STEP = 40 -- pixels between two windows of the cascade, each way

local on = {} -- the workspace ids it's on for

-- tells the bar which workspaces are floating: "floatspace,<id>,<id>..."
function M.announce()
	local ids = {}
	for id in pairs(on) do
		ids[#ids + 1] = tostring(id)
	end
	hl.dispatch(hl.dsp.event("floatspace," .. table.concat(ids, ",")))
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

-- `id`: the workspace (the bar's switch), the active one without it
function M.toggle(id)
	local ws = type(id) == "number" and hl.get_workspace(tostring(id)) or hl.get_active_workspace()
	if ws == nil or ws.id == nil then
		return
	end
	local float_all = not on[ws.id]
	on[ws.id] = float_all or nil
	local all = windows(ws.id)
	for i, w in ipairs(all) do
		if float_all then
			place(w, i - 1, #all)
		elseif w.floating then
			hl.dispatch(hl.dsp.window.float({ window = w, action = "disable" }))
		end
	end
	M.announce()
end

-- a window opening on a floating workspace floats, the next step of the cascade
hl.on("window.open", function(w)
	if w and w.workspace and on[w.workspace.id] and not w.floating then
		local n = #windows(w.workspace.id) -- itself included: one step past the cascade of the others
		place(w, n - 1, math.max(n - 1, 1))
	end
end)

hl.on("workspace.removed", function(ws)
	if ws and ws.id and on[ws.id] then
		on[ws.id] = nil
		M.announce()
	end
end)

return M
