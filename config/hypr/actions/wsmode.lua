-- Whether a workspace is tiled or floating: it follows its windows. All tiled: tiled; all floating: floating; some
-- of each: mixed. A window floats once dragged by its title bar and let go mid-screen (actions/snap.lua), with
-- SUPER + SHIFT + F or the title bar's float dot (actions/floating.lua); it tiles again let go on an edge of the
-- screen, by the same key or dot. Such a window carries the tag "floated" (Hyprland keeps tags through a reload).
-- The windows floating on their own aren't counted: the pinned popout, and the dialogs and apps the rules float
-- (config/rules.lua), so a file picker doesn't change a workspace.
-- The switch, SUPER + CTRL + F and the glyph after the bar's workspace dots (quickshell/services/windows/WsMode.qml):
-- a tiled workspace floats whole, its windows at the floating size (SUPER + SHIFT + F's) in a cascade centred on the
-- screen, each OFFSET px right of and below the one before, the main window at the back; a floating or mixed one
-- tiles whole. Switched while empty, it's floating until a window opens there.
-- A new window joins its workspace: it floats on a floating one, at the floating size, OFFSET past the floating
-- window furthest down the cascade (centred when there's none, or no room past it); it tiles otherwise.
-- The bar is told at each change as a custom event, "wsmode,<id>=float|mixed,..." (a workspace not there is tiled).
local M = {}

M.TAG = "floated"

local function tagged(w)
	for _, t in ipairs(type(w.tags) == "table" and w.tags or {}) do
		if t == M.TAG then
			return true
		end
	end
	return false
end

local announce

-- `w` one you floated (`on`), or not any more
function M.mark(w, on)
	if w ~= nil and tagged(w) ~= on then
		hl.dispatch(hl.dsp.window.tag({ window = w, tag = (on and "+" or "-") .. M.TAG }))
		announce()
	end
end

-- the windows of `id` counted, floated (by you) and tiled, but `but` (a window closing, still listed, or opening)
local function counted(id, but)
	local floated, tiled = {}, {}
	for _, w in ipairs(hl.get_windows({ workspace = tostring(id), mapped = true })) do
		if not w.pinned and w.address ~= but then
			if not w.floating then
				tiled[#tiled + 1] = w
			elseif tagged(w) then
				floated[#floated + 1] = w
			end
		end
	end
	return floated, tiled
end

local pending = {} -- id -> true: an empty workspace switched to floating

-- "tile", "float" or "mixed"
local function mode(floated, tiled, id)
	if #floated == 0 and #tiled == 0 then
		return pending[id] and "float" or "tile"
	end
	return #floated == 0 and "tile" or #tiled == 0 and "float" or "mixed"
end

function M.mode(id, but)
	local floated, tiled = counted(id, but)
	return mode(floated, tiled, id)
end

local told = nil -- the event last sent

-- tells the bar the workspaces not tiled: "wsmode,<id>=float|mixed,..." (`gone`: a window closing). `force`: even
-- when nothing changed, for the bar asking after a restart
function announce(gone, force)
	local ids = {}
	for id in pairs(pending) do
		ids[id] = true
	end
	for _, w in ipairs(hl.get_windows({ mapped = true })) do
		local ws = w.workspace
		if ws ~= nil and ws.id ~= nil then
			ids[ws.id] = true
		end
	end
	local out = {}
	for id in pairs(ids) do
		local m = M.mode(id, gone)
		if m ~= "tile" then
			out[#out + 1] = id .. "=" .. m
		end
	end
	table.sort(out)
	local text = "wsmode," .. table.concat(out, ",")
	if text ~= told or force then
		told = text
		hl.dispatch(hl.dsp.event(text))
	end
end

-- the bar, as it starts or after a reload: told even when nothing changed
function M.announce()
	announce(nil, true)
end

local function workspace(id)
	local ws = type(id) == "number" and hl.get_workspace(tostring(id)) or hl.get_active_workspace()
	return ws ~= nil and ws.id or nil
end

-- every window you floated on workspace `id` (the active one without it) tiled again
function M.tile_all(id)
	id = workspace(id)
	if id == nil then
		return
	end
	pending[id] = nil
	-- back to front: a cascade the switch made tiles again as it was, the window at its back the main one
	local floated = counted(id)
	table.sort(floated, function(a, b)
		return a.at.x + a.at.y < b.at.x + b.at.y
	end)
	for _, w in ipairs(floated) do
		hl.dispatch(hl.dsp.window.float({ window = w, action = "disable" }))
	end
	announce()
end

M.OFFSET = 32 -- px between the windows of a cascade

-- the screen showing workspace `id` (`w`'s, or the active one, when none does): its room, without the bar and the
-- dock, and the floating size there
local function room(id, w)
	local m = nil
	for _, o in ipairs(hl.get_monitors()) do
		if o.active_workspace ~= nil and o.active_workspace.id == id then
			m = o
		end
	end
	m = m or (w and w.monitor) or hl.get_active_monitor()
	if m == nil then
		return nil
	end
	local width, height = m.width / m.scale, m.height / m.scale
	if m.transform % 2 == 1 then
		width, height = height, width
	end
	local r = m.reserved
	local f = require("actions.floating").fraction
	return {
		x = m.x + r.left,
		y = m.y + r.top,
		w = width - r.left - r.right,
		h = height - r.top - r.bottom,
	}, { x = math.floor(width * f + 0.5), y = math.floor(height * f + 0.5) }
end

-- `w` floating at `size`, its top left corner at `at`
local function put(w, at, size)
	hl.dispatch(hl.dsp.window.float({ window = w, action = "enable" }))
	hl.dispatch(hl.dsp.window.resize({ x = size.x, y = size.y, window = w }))
	hl.dispatch(hl.dsp.window.move({ x = math.floor(at.x + 0.5), y = math.floor(at.y + 0.5), window = w }))
	M.mark(w, true)
end

-- every tiled window of workspace `id` floating, in a cascade centred on the screen
function M.float_all(id)
	id = workspace(id)
	if id == nil then
		return
	end
	local _, tiled = counted(id)
	if #tiled == 0 then
		pending[id] = true
	end
	local r, size = room(id, tiled[1])
	if r ~= nil then
		-- in master's order, read before any floats (each one floated moves the others): the main window first,
		-- at the back
		table.sort(tiled, function(a, b)
			if a.at.x ~= b.at.x then
				return a.at.x < b.at.x
			end
			return a.at.y < b.at.y
		end)
		local shift = (#tiled - 1) / 2
		for i, w in ipairs(tiled) do
			local k = i - 1 - shift
			put(w, {
				x = r.x + (r.w - size.x) / 2 + k * M.OFFSET,
				y = r.y + (r.h - size.y) / 2 + k * M.OFFSET,
			}, size)
		end
	end
	announce()
end

-- SUPER + CTRL + F and the bar's glyph: a tiled workspace floats, a floating or mixed one tiles
function M.toggle(id)
	id = workspace(id)
	if id ~= nil then
		if M.mode(id) == "tile" then
			M.float_all(id)
		else
			M.tile_all(id)
		end
	end
end

-- a window tiled again, by whatever means, isn't one you floated any more
hl.on("window.update_state", function(w, changes)
	if w ~= nil and changes.float == false then
		M.mark(w, false)
	end
	announce()
end)

-- a new window floats on a floating workspace (one the rules float stays as they made it)
hl.on("window.open", function(w)
	local ws = w and w.workspace
	if ws ~= nil and ws.id ~= nil and not w.floating and not w.pinned and M.mode(ws.id, w.address) == "float" then
		pending[ws.id] = nil
		local r, size = room(ws.id, w)
		if r ~= nil then
			local at = { x = r.x + (r.w - size.x) / 2, y = r.y + (r.h - size.y) / 2 }
			local last = nil
			for _, o in ipairs((counted(ws.id, w.address))) do
				if last == nil or o.at.x + o.at.y > last.at.x + last.at.y then
					last = o
				end
			end
			if last ~= nil then
				local x, y = last.at.x + M.OFFSET, last.at.y + M.OFFSET
				if x + size.x <= r.x + r.w and y + size.y <= r.y + r.h then
					at = { x = x, y = y }
				end
			end
			put(w, at, size)
		end
	end
	announce()
end)
hl.on("window.move_to_workspace", function()
	announce()
end)
hl.on("window.close", function(w)
	announce(w and w.address)
end)

return M
