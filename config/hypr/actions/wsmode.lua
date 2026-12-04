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
local screen = require("lib.screen")

local M = {}

M.TAG = "floated"
M.OFFSET = 32 -- px between the windows of a cascade

local function tagged(w)
	for _, t in ipairs(type(w.tags) == "table" and w.tags or {}) do
		if t == M.TAG then
			return true
		end
	end
	return false
end

-- master's order: the main window, then the stack from the top
local function by_place(a, b)
	if a.at.x ~= b.at.x then
		return a.at.x < b.at.x
	end
	return a.at.y < b.at.y
end

-- the windows of workspace `id` counted: those you floated, and the tiled ones in master's order. `but`: an address
-- left out (a window closing, still listed, opening, or dragged)
function M.windows(id, but)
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
	table.sort(tiled, by_place)
	return floated, tiled
end

local pending = {} -- id -> true: an empty workspace switched to floating

-- "tile", "float" or "mixed", from the counts of floated and tiled windows of workspace `id`
local function mode(floated, tiled, id)
	if floated == 0 and tiled == 0 then
		return pending[id] and "float" or "tile"
	end
	return floated == 0 and "tile" or tiled == 0 and "float" or "mixed"
end

function M.mode(id, but)
	local floated, tiled = M.windows(id, but)
	return mode(#floated, #tiled, id)
end

local told = nil -- the event last sent
local quiet = false -- while a switch floats or tiles a workspace's windows: told once, after

-- tells the bar the workspaces not tiled: "wsmode,<id>=float|mixed,..." (`gone`: a window closing). `force`: even
-- when nothing changed, for the bar asking after a restart
local function announce(gone, force)
	if quiet then
		return
	end
	local counts = {} -- id -> { floated, tiled }
	for id in pairs(pending) do
		counts[id] = { 0, 0 }
	end
	for _, w in ipairs(hl.get_windows({ mapped = true })) do
		local ws = w.workspace
		if ws ~= nil and ws.id ~= nil and not w.pinned and w.address ~= gone then
			local c = counts[ws.id] or { 0, 0 }
			counts[ws.id] = c
			if not w.floating then
				c[2] = c[2] + 1
			elseif tagged(w) then
				c[1] = c[1] + 1
			end
		end
	end
	local out = {}
	for id, c in pairs(counts) do
		local m = mode(c[1], c[2], id)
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

-- `w` one you floated (`on`), or not any more
function M.mark(w, on)
	if w ~= nil and tagged(w) ~= on then
		hl.dispatch(hl.dsp.window.tag({ window = w, tag = (on and "+" or "-") .. M.TAG }))
		announce()
	end
end

-- `w` floating at `size`, its top left corner at `at`
local function float(w, at, size)
	hl.dispatch(hl.dsp.window.float({ window = w, action = "enable" }))
	screen.place(w, at, size)
	M.mark(w, true)
end

-- the floating size on screen `s`, and where it's centred
local function centre(s)
	local f = require("actions.floating").fraction -- (floating.lua needs this module: required once loaded)
	local size = { x = math.floor(s.box.w * f + 0.5), y = math.floor(s.box.h * f + 0.5) }
	local r = s.room
	return size, { x = r.x + (r.w - size.x) / 2, y = r.y + (r.h - size.y) / 2 }
end

local function workspace(id)
	local ws = type(id) == "number" and hl.get_workspace(tostring(id)) or hl.get_active_workspace()
	return ws ~= nil and ws.id or nil
end

-- every window you floated on workspace `id` (the active one without it) tiled again, back to front: a cascade the
-- switch made tiles again as it was, the window at its back the main one
function M.tile_all(id)
	id = workspace(id)
	if id == nil then
		return
	end
	pending[id] = nil
	local floated = M.windows(id)
	table.sort(floated, function(a, b)
		return a.at.x + a.at.y < b.at.x + b.at.y
	end)
	quiet = true
	for _, w in ipairs(floated) do
		hl.dispatch(hl.dsp.window.float({ window = w, action = "disable" }))
	end
	quiet = false
	announce()
end

-- every tiled window of workspace `id` floating, in a cascade centred on the screen: in master's order, read before
-- any floats (each one floated moves the others), the main window at the back
function M.float_all(id)
	id = workspace(id)
	if id == nil then
		return
	end
	local _, tiled = M.windows(id)
	local s = screen.showing(id, tiled[1])
	if #tiled == 0 then
		pending[id] = true
	elseif s ~= nil then
		local size, at = centre(s)
		local shift = (#tiled - 1) / 2
		quiet = true
		for i, w in ipairs(tiled) do
			local k = (i - 1 - shift) * M.OFFSET
			float(w, { x = at.x + k, y = at.y + k }, size)
		end
		quiet = false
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

-- a new window floats on a floating workspace (one the rules float stays as they made it), past the cascade's last
hl.on("window.open", function(w)
	local ws = w and w.workspace
	if ws ~= nil and ws.id ~= nil and not w.floating and not w.pinned and M.mode(ws.id, w.address) == "float" then
		pending[ws.id] = nil
		local s = screen.showing(ws.id, w)
		if s ~= nil then
			local size, at = centre(s)
			local last = nil
			for _, o in ipairs((M.windows(ws.id, w.address))) do
				if last == nil or o.at.x + o.at.y > last.at.x + last.at.y then
					last = o
				end
			end
			if last ~= nil then
				local x, y = last.at.x + M.OFFSET, last.at.y + M.OFFSET
				if x + size.x <= s.room.x + s.room.w and y + size.y <= s.room.y + s.room.h then
					at = { x = x, y = y }
				end
			end
			float(w, at, size)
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
