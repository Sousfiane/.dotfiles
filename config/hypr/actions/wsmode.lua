-- Whether a workspace is tiled or floating: it follows its windows. All tiled: tiled; all floating: floating; some
-- of each: mixed. A window floats once dragged by its title bar and let go mid-screen (actions/snap.lua), with
-- SUPER + SHIFT + F or the title bar's float dot (actions/floating.lua); it tiles again let go on an edge of the
-- screen, by the same key or dot. Such a window carries the tag "floated" (Hyprland keeps tags through a reload).
-- The windows floating on their own aren't counted: the pinned popout, and the dialogs and apps the rules float
-- (config/rules.lua), so a file picker doesn't change a workspace. A tiled window Hyprland floats for a drag
-- (actions/windrag.lua tells which) counts as tiled until it's let go.
-- The switch, SUPER + T and the glyph after the bar's workspace dots (quickshell/services/windows/WsMode.qml):
-- a tiled or mixed workspace (the bar shows both tiled) floats whole, its tiled windows at the floating size
-- (SUPER + SHIFT + F's) in a cascade centred on the screen, each OFFSET px right of and below the one before, the main
-- window at the back; a floating one tiles whole. Switched while empty, it's floating until a window opens there, or
-- until it's gone (left empty).
-- A window tiled again (by the switch, SUPER + SHIFT + F or the float dot, or let go on an edge) is remembered where
-- it floated: floated again, it goes back there, at its size, the same place from the top left corner of the screen
-- it's shown on, moved in so it's all on it; the cascade is for the others, and one bigger than the screen. Kept
-- through a reload in Hyprland's folder for this session ($XDG_RUNTIME_DIR/hypr/<instance>/floats), gone with it.
-- A new window joins its workspace: it floats on a floating one, at the floating size, OFFSET past the floating
-- window furthest down the cascade (centred when there's none, or no room past it); it tiles otherwise.
-- The bar is told at each change as a custom event, "wsmode,<id>,<id>...": the floating workspaces (it shows a mixed
-- one tiled, as the switch treats it).
local screen = require("lib.screen")
local state = require("lib.state")

local M = {}

M.TAG = "floated"
M.OFFSET = 32 -- px between the windows of a cascade

local held = nil -- the address of the tiled window Hyprland floated for a drag (M.hold)

local function tagged(w)
	for _, t in ipairs(type(w.tags) == "table" and w.tags or {}) do
		if t == M.TAG then
			return true
		end
	end
	return false
end

-- "tiled", "floated" (one you floated) or nil (not counted) for window `w`
local function counted(w)
	if w.pinned then
		return nil
	elseif not w.floating or w.address == held then
		return "tiled"
	end
	return tagged(w) and "floated" or nil
end

-- how far down a cascade `w` is
local function depth(w)
	return w.at.x + w.at.y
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
	local out = { floated = {}, tiled = {} }
	for _, w in ipairs(hl.get_windows({ workspace = tostring(id), mapped = true })) do
		local kind = w.address ~= but and counted(w)
		if kind then
			table.insert(out[kind], w)
		end
	end
	table.sort(out.tiled, by_place)
	return out.floated, out.tiled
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
local quiet = false -- while windows are floated or tiled several changes at a time: told once, after

-- tells the bar the floating workspaces: "wsmode,<id>,<id>..." (`gone`: a window closing). `force`: even when nothing
-- changed, for the bar asking after a restart
local function announce(gone, force)
	if quiet then
		return
	end
	local counts = {} -- id -> { floated = n, tiled = n }
	for id in pairs(pending) do
		counts[id] = { floated = 0, tiled = 0 }
	end
	for _, w in ipairs(hl.get_windows({ mapped = true })) do
		local ws = w.workspace
		local kind = ws ~= nil and ws.id ~= nil and w.address ~= gone and counted(w)
		if kind then
			local c = counts[ws.id] or { floated = 0, tiled = 0 }
			counts[ws.id] = c
			c[kind] = c[kind] + 1
		end
	end
	local out = {}
	for id, c in pairs(counts) do
		if mode(c.floated, c.tiled, id) == "float" then
			out[#out + 1] = id
		end
	end
	table.sort(out)
	local text = "wsmode," .. table.concat(out, ",")
	if text ~= told or force then
		told = text
		hl.dispatch(hl.dsp.event(text))
	end
end

-- where windows last floated: address -> { at, size }
local RUN, INSTANCE = os.getenv("XDG_RUNTIME_DIR"), os.getenv("HYPRLAND_INSTANCE_SIGNATURE")
local DIR = RUN and INSTANCE and (RUN .. "/hypr/" .. INSTANCE .. "/") -- nil: kept in memory only
local FILE = "floats"
local boxes = nil -- read on first use

local function remembered()
	if boxes == nil then
		boxes = {}
		for line in (DIR and state.read(FILE, DIR) or ""):gmatch("[^\n]+") do
			local a, x, y, w, h = line:match("^(%S+) (%-?%d+) (%-?%d+) (%d+) (%d+)$")
			if a then
				boxes[a] = { at = { x = tonumber(x), y = tonumber(y) }, size = { x = tonumber(w), y = tonumber(h) } }
			end
		end
	end
	return boxes
end

local function keep()
	if DIR then
		local out = {}
		for a, b in pairs(boxes) do
			local n = { b.at.x, b.at.y, b.size.x, b.size.y }
			for i, v in ipairs(n) do
				n[i] = math.floor(v + 0.5)
			end
			out[#out + 1] = ("%s %d %d %d %d\n"):format(a, table.unpack(n))
		end
		table.sort(out)
		state.write(FILE, table.concat(out), DIR)
	end
end

-- `w`, floating, about to tile: where it is, or `box` ({ at, size }) when given, for when it floats again. Kept from
-- the top left corner of the screen it's on. Not while it's fullscreen or maximized, which isn't where it floats: the
-- place kept before stays
function M.remember(w, box)
	if box == nil and (w.fullscreen or 0) ~= 0 then
		return
	end
	box = box or { at = w.at, size = w.size }
	local s = screen.under({ x = box.at.x + box.size.x / 2, y = box.at.y + box.size.y / 2 }) or screen.around(w)
	if s == nil then
		return
	end
	remembered()[w.address] = {
		at = { x = box.at.x - s.box.x, y = box.at.y - s.box.y },
		size = { x = box.size.x, y = box.size.y },
	}
	keep()
end

local function clamp(v, low, high)
	return math.max(low, math.min(v, high))
end

-- where `w` last floated, put on screen `s`: the same place from its top left corner, moved in so it's all on it.
-- Nil when there's none, or it's bigger than the screen
function M.recall(w, s)
	local b, box = remembered()[w.address], s.box
	if b == nil or b.size.x > box.w or b.size.y > box.h then
		return nil
	end
	return {
		at = {
			x = clamp(box.x + b.at.x, box.x, box.x + box.w - b.size.x),
			y = clamp(box.y + b.at.y, box.y, box.y + box.h - b.size.y),
		},
		size = b.size,
	}
end

local function forget(address)
	if remembered()[address] ~= nil then
		boxes[address] = nil
		keep()
	end
end

-- runs `f`, the bar told once, after
local function hushed(f)
	local was = quiet
	quiet = true
	local ok, err = pcall(f)
	quiet = was
	if not ok then
		error(err, 0)
	end
	announce()
end

-- the bar, as it starts or after a reload: told even when nothing changed
function M.announce()
	announce(nil, true)
end

-- whether this module is floating or tiling windows itself: a window floated now isn't lifted by a drag
function M.busy()
	return quiet
end

-- `address`: the tiled window Hyprland floated for a drag, counted tiled till it's let go (actions/windrag.lua)
function M.hold(address)
	if held ~= address then
		held = address
		announce()
	end
end

-- the drag of the window Hyprland floated for it is over
function M.release()
	M.hold(nil)
end

-- `f` a moment later: once what Hyprland does in the same go is done (straight away without timers: the tests)
local function later(f)
	if hl.timer == nil then
		return f()
	end
	hl.timer(f, { timeout = 30, type = "oneshot" })
end

-- `w` one you floated (`on`), or not any more
function M.mark(w, on)
	if w ~= nil and tagged(w) ~= on then
		hl.dispatch(hl.dsp.window.tag({ window = w, tag = (on and "+" or "-") .. M.TAG }))
		announce()
	end
end

-- `w` floating at `size`, its top left corner at `at`: one you floated
function M.float(w, at, size)
	hushed(function()
		hl.dispatch(hl.dsp.window.float({ window = w, action = "enable" }))
		screen.place(w, at, size)
		M.mark(w, true)
	end)
end

-- the floating size on screen `s`, and the top left corner that centres it
function M.centre(s)
	local size = screen.part(s, require("actions.floating").fraction) -- (floating.lua needs this module)
	return size, screen.centred(s, size)
end

local function workspace(id)
	local ws = type(id) == "number" and hl.get_workspace(tostring(id)) or hl.get_active_workspace()
	return ws ~= nil and ws.id or nil
end

-- every window you floated on workspace `id` (the active one without it) tiled again, back to front: a cascade the
-- switch made tiles again as it was, the window at its back the main one. Each remembered where it was
function M.tile_all(id)
	id = workspace(id)
	if id == nil then
		return
	end
	pending[id] = nil
	local floated = M.windows(id)
	table.sort(floated, function(a, b)
		return depth(a) < depth(b)
	end)
	hushed(function()
		for _, w in ipairs(floated) do
			M.remember(w)
			hl.dispatch(hl.dsp.window.float({ window = w, action = "disable" }))
		end
	end)
end

-- every tiled window of workspace `id` floating: back where it last floated, the others in a cascade centred on the
-- screen, on top. In master's order, read before any floats (each one floated moves the others), the main window at
-- the back
function M.float_all(id)
	id = workspace(id)
	if id == nil then
		return
	end
	local _, tiled = M.windows(id)
	local s = screen.showing(id, tiled[1])
	if #tiled == 0 then
		pending[id] = true
		announce()
	elseif s ~= nil then
		local size, at = M.centre(s)
		local fresh = {}
		hushed(function()
			for _, w in ipairs(tiled) do
				local b = M.recall(w, s)
				if b then
					M.float(w, b.at, b.size)
				else
					fresh[#fresh + 1] = w
				end
			end
			local shift = (#fresh - 1) / 2
			for i, w in ipairs(fresh) do
				local k = (i - 1 - shift) * M.OFFSET
				M.float(w, { x = at.x + k, y = at.y + k }, size)
			end
		end)
	end
end

-- SUPER + T and the bar's glyph: a floating workspace tiles, a tiled or mixed one floats
function M.toggle(id)
	id = workspace(id)
	if id ~= nil then
		if M.mode(id) == "float" then
			M.tile_all(id)
		else
			M.float_all(id)
		end
	end
end

-- a window tiled again, by whatever means, isn't one you floated any more. One floated is told a moment later: a
-- drag lifts a tiled window just before it focuses it, which is when windrag.lua holds it as tiled
hl.on("window.update_state", function(w, changes)
	if w ~= nil and changes.float == false then
		if w.address == held then
			held = nil
		end
		M.mark(w, false)
	end
	if changes.float == true then
		later(announce)
	else
		announce()
	end
end)

-- a new window floats on a floating workspace (one the rules float stays as they made it), past the cascade's last
hl.on("window.open", function(w)
	local ws = w and w.workspace
	if ws ~= nil and ws.id ~= nil and not w.floating and not w.pinned and M.mode(ws.id, w.address) == "float" then
		pending[ws.id] = nil
		local s = screen.showing(ws.id, w)
		if s ~= nil then
			local size, at = M.centre(s)
			local last = nil
			for _, o in ipairs((M.windows(ws.id, w.address))) do
				if last == nil or depth(o) > depth(last) then
					last = o
				end
			end
			if last ~= nil then
				local x, y = last.at.x + M.OFFSET, last.at.y + M.OFFSET
				if x + size.x <= s.room.x + s.room.w and y + size.y <= s.room.y + s.room.h then
					at = { x = x, y = y }
				end
			end
			M.float(w, at, size)
			return
		end
	end
	announce()
end)
hl.on("window.move_to_workspace", function()
	announce()
end)
hl.on("window.close", function(w)
	if w ~= nil then
		forget(w.address)
	end
	announce(w and w.address)
end)
-- an empty workspace switched to floating and left: gone, and forgotten
hl.on("workspace.removed", function(ws)
	local id = ws and ws.id
	if id ~= nil and pending[id] then
		pending[id] = nil
		announce()
	end
end)

return M
