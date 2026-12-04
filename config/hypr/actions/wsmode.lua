-- Whether a workspace is tiled or floating: it follows its windows. It floats when every window counted floats, and
-- is tiled otherwise: one tiled window among floating ones keeps it tiled. A window floats once dragged by its title
-- bar and let go mid-screen (actions/snap.lua), with SUPER + SHIFT + F or the title bar's float dot
-- (actions/floating.lua); it tiles again let go on an edge of the screen, by the same key or dot. Such a window
-- carries the tag "floated" (Hyprland keeps tags through a reload).
-- The windows floating on their own aren't counted: the pinned popout, and the dialogs and apps the rules float
-- (config/rules.lua), so a file picker doesn't change a workspace. A tiled window Hyprland floats for a drag
-- (actions/windrag.lua tells which) counts as tiled until it's let go.
-- The switch, SUPER + T and the glyph after the bar's workspace dots (quickshell/services/windows/WsMode.qml):
-- a tiled workspace floats whole, its tiled windows at the floating size (FRACTION of the screen, SUPER + SHIFT + F's
-- too) in a cascade centred on the screen, each OFFSET px right of and below the one before, the main
-- window at the back; a floating one tiles whole. Switched while empty, it's floating until a window opens there, or
-- until it's gone (left empty).
-- A window tiled again (by the switch, SUPER + SHIFT + F or the float dot, or let go on an edge) is remembered where
-- it floated: floated again, it goes back there, at its size, the same place from the top left corner of the screen
-- it's shown on, moved in so it's all on it; the cascade is for the others, and one bigger than the screen. Its app
-- keeps that place too, and the place of its window closed while floating: a window of the app with none of its own
-- floats there, unless another window floats there already. Kept through a reload in Hyprland's folder for this
-- session ($XDG_RUNTIME_DIR/hypr/<instance>/floats), gone with it.
-- The same for a workspace floated whole: its tiles (master's order, the main window's share of the width, the stack's
-- heights), kept as it floats (tiles), put back as the switch tiles it again, for the windows still there.
-- A new window joins its workspace: it floats on a floating one, where its app's window last floated, or else at the
-- floating size, OFFSET past the floating window furthest down the cascade (centred when there's none, or no room
-- past it); it tiles otherwise.
-- The bar is told at each change as a custom event, "wsmode,<id>,<id>...": the floating workspaces.
local cursor = require("lib.cursor")
local options = require("lib.options")
local screen = require("lib.screen")
local state = require("lib.state")

local M = {}

M.TAG = "floated"
M.OFFSET = 32 -- px between the windows of a cascade
M.FRACTION = 2 / 3 -- of the screen's width and height, a window floated by hand: 1280 x 720 on a 1080p screen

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

-- whether workspace `id` floats, from the counts of its floated and tiled windows
local function floats(floated, tiled, id)
	if floated == 0 and tiled == 0 then
		return pending[id] == true
	end
	return tiled == 0
end

-- whether workspace `id` floats, window `but` left out
function M.floats(id, but)
	local floated, tiled = M.windows(id, but)
	return floats(#floated, #tiled, id)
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
		if floats(c.floated, c.tiled, id) then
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

local RUN, INSTANCE = os.getenv("XDG_RUNTIME_DIR"), os.getenv("HYPRLAND_INSTANCE_SIGNATURE")
local DIR = RUN and INSTANCE and (RUN .. "/hypr/" .. INSTANCE .. "/") -- nil: kept in memory only

local function round(v)
	return math.floor(v + 0.5)
end

-- a table kept in the session's folder, in file `name`, read on first use: a line each, `parse(line)` giving its key
-- and value, `format(key, value)` its line
local function stored(name, parse, format)
	local t = nil
	local o = {}
	function o.get()
		if t == nil then
			t = {}
			for line in (DIR and state.read(name, DIR) or ""):gmatch("[^\n]+") do
				local k, v = parse(line)
				if k ~= nil then
					t[k] = v
				end
			end
		end
		return t
	end
	function o.save()
		if DIR then
			local out = {}
			for k, v in pairs(o.get()) do
				out[#out + 1] = format(k, v) .. "\n"
			end
			table.sort(out)
			state.write(name, table.concat(out), DIR)
		end
	end
	return o
end

-- where windows last floated: address -> { at, size }, `at` from the top left corner of the screen
local boxes = stored("floats", function(line)
	local a, x, y, w, h = line:match("^(%S+) (%-?%d+) (%-?%d+) (%d+) (%d+)$")
	if a then
		return a, { at = { x = tonumber(x), y = tonumber(y) }, size = { x = tonumber(w), y = tonumber(h) } }
	end
end, function(a, b)
	return ("%s %d %d %d %d"):format(a, round(b.at.x), round(b.at.y), round(b.size.x), round(b.size.y))
end)

-- the tiles of a workspace floated whole: id -> { { address, size }, ... } in master's order, with `split`: the main
-- window's share of the width (0 when it wasn't read)
local tiles = stored("tiles", function(line)
	local id, split, rest = line:match("^(%-?%d+) ([%d.]+) (.*)$")
	if id == nil then
		return nil
	end
	local list = { split = tonumber(split) }
	for a, w, h in rest:gmatch("(%S+) (%d+) (%d+)") do
		list[#list + 1] = { address = a, size = { x = tonumber(w), y = tonumber(h) } }
	end
	return tonumber(id), list
end, function(id, list)
	local parts = { tostring(id), ("%.4f"):format(list.split or 0) }
	for _, t in ipairs(list) do
		parts[#parts + 1] = ("%s %d %d"):format(t.address, round(t.size.x), round(t.size.y))
	end
	return table.concat(parts, " ")
end)

-- the key of `w`'s app among the places kept: "@" and its class (nil without one)
local function app(w)
	if type(w.class) ~= "string" or w.class == "" then
		return nil
	end
	return "@" .. (w.class:gsub("%s", "_"))
end

-- `w`, floating, about to tile or closing: where it is, or `box` ({ at, size }) when given, for when it floats again,
-- and for its app's next window. Kept from the top left corner of the screen it's on. Not while it's fullscreen or
-- maximized, which isn't where it floats: the place kept before stays. Not saved: M.remember saves
local function keep(w, box)
	if box == nil and (w.fullscreen or 0) ~= 0 then
		return
	end
	box = box or { at = w.at, size = w.size }
	local s = screen.under({ x = box.at.x + box.size.x / 2, y = box.at.y + box.size.y / 2 }) or screen.around(w)
	if s ~= nil then
		local b = {
			at = { x = box.at.x - s.box.x, y = box.at.y - s.box.y },
			size = { x = box.size.x, y = box.size.y },
		}
		boxes.get()[w.address] = b
		local key = app(w)
		if key ~= nil then
			boxes.get()[key] = b
		end
	end
end

function M.remember(w, box)
	keep(w, box)
	boxes.save()
end

-- whether another window floats with its top left corner at `at` on `w`'s workspace
local function taken(w, at)
	local ws = w.workspace
	if ws == nil or ws.id == nil then
		return false
	end
	for _, o in ipairs(hl.get_windows({ workspace = tostring(ws.id), mapped = true })) do
		if o.address ~= w.address and o.floating and math.abs(o.at.x - at.x) <= 2 and math.abs(o.at.y - at.y) <= 2 then
			return true
		end
	end
	return false
end

-- where `w` last floated, put on screen `s`: the same place from its top left corner, moved in so it's all in its
-- room, title bar and border too (screen.fit). Without one, where its app's window last floated, unless another
-- window floats there already. Nil when there's none, or it doesn't fit there
function M.recall(w, s)
	local b, own = boxes.get()[w.address], true
	if b == nil then
		local key = app(w)
		b, own = key and boxes.get()[key], false
	end
	if b == nil or not screen.fits(s, b.size) then
		return nil
	end
	local at = screen.fit(s, { x = s.box.x + b.at.x, y = s.box.y + b.at.y }, b.size)
	if not own and taken(w, at) then
		return nil
	end
	return { at = at, size = b.size }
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

-- `f` a moment later (`ms`, 30 without it): once what Hyprland does in the same go is done (straight away without
-- timers: the tests)
local function later(f, ms)
	if hl.timer == nil then
		return f()
	end
	hl.timer(f, { timeout = ms or 30, type = "oneshot" })
end

local SETTLED = 350 -- ms: the windows' animation over (config/animations.lua: 300 ms)

-- `w` one you floated (`on`), or not any more
function M.mark(w, on)
	if w ~= nil and tagged(w) ~= on then
		hl.dispatch(hl.dsp.window.tag({ window = w, tag = (on and "+" or "-") .. M.TAG }))
		announce()
	end
end

-- `w` floating at `size`, its top left corner at `at`: one you floated. Moved in so its title bar isn't under the
-- bar or the dock, nor past an edge of its screen (the one `at` is on)
function M.float(w, at, size)
	local s = screen.under({ x = at.x + size.x / 2, y = at.y + size.y / 2 }) or screen.around(w)
	if s ~= nil then
		at = screen.fit(s, at, size)
	end
	hushed(function()
		hl.dispatch(hl.dsp.window.float({ window = w, action = "enable" }))
		screen.place(w, at, size)
		M.mark(w, true)
	end)
end

-- the floating size on screen `s`, and the top left corner that centres it
function M.centre(s)
	local size = screen.part(s, M.FRACTION)
	return size, screen.centred(s, size)
end

-- where `w` floats on screen `s`: where it last floated ({ at, size }), centred at the floating size without it
function M.spot(w, s)
	local b = M.recall(w, s)
	if b == nil then
		local size, at = M.centre(s)
		b = { at = at, size = size }
	end
	return b
end

local function workspace(id)
	local ws = type(id) == "number" and hl.get_workspace(tostring(id)) or hl.get_active_workspace()
	return ws ~= nil and ws.id or nil
end

-- the heights kept for workspace `id`'s stack given back, once its windows have settled: master's resize puts every
-- window in its place at once, cutting their animation short. Each window of the stack but the last one, which takes
-- what's left; only when they're the windows that were kept, in that order (one more or less: the sizes don't fit)
local function restack(id, kept)
	later(function()
		local _, windows = M.windows(id)
		if #windows ~= #kept or #windows < 3 then
			return
		end
		for i, w in ipairs(windows) do
			if w.address ~= kept[i].address then
				return
			end
		end
		cursor.still(function()
			for i = 2, #windows - 1 do
				local w, size = windows[i], kept[i].size
				if math.abs(w.size.y - size.y) > 1 then
					hl.dispatch(hl.dsp.window.resize({ x = w.size.x, y = size.y, window = w }))
				end
			end
		end)
	end, SETTLED)
end

-- every window you floated on workspace `id` tiled again. In the order its tiles were kept in as it floated whole, at
-- their sizes; the others after, back to front: a cascade the switch made tiles again as it was, the window at its
-- back the main one. Each remembered where it was. The split comes from master.mfact, which master gives a main window
-- made with none there: set to the kept one for that while
local function tile_all(id)
	pending[id] = nil
	local floated = M.windows(id)
	local kept = tiles.get()[id] or {}
	local rank = {}
	for i, t in ipairs(kept) do
		rank[t.address] = i
	end
	table.sort(floated, function(a, b)
		local ra, rb = rank[a.address] or math.huge, rank[b.address] or math.huge
		if ra ~= rb then
			return ra < rb
		end
		return depth(a) < depth(b)
	end)
	-- master makes a window that joins two tiled ones or more the main window when the focused window isn't one of
	-- its stack: the window tiled just before is focused, so each joins the bottom of the stack. Focus given back after
	local focused = hl.get_active_window()
	local split = (kept.split or 0) > 0
		and floated[1] ~= nil
		and floated[1].address == (kept[1] or {}).address
		and kept.split
	for _, w in ipairs(floated) do
		keep(w)
	end
	boxes.save()
	options.with({ cursor = { no_warps = true }, master = split and { mfact = split } or nil }, hushed, function()
		for i, w in ipairs(floated) do
			if i >= 3 then
				hl.dispatch(hl.dsp.focus({ window = floated[i - 1] }))
			end
			hl.dispatch(hl.dsp.window.float({ window = w, action = "disable" }))
		end
		if focused ~= nil and #floated >= 3 then
			hl.dispatch(hl.dsp.focus({ window = focused }))
		end
	end)
	restack(id, kept)
	if tiles.get()[id] ~= nil then
		tiles.get()[id] = nil
		tiles.save()
	end
end

-- every tiled window of workspace `id` floating: back where it last floated, the others in a cascade centred on the
-- screen, on top. In master's order, read before any floats (each one floated moves the others), the main window at
-- the back
local function float_all(id)
	local _, tiled = M.windows(id)
	local s = screen.showing(id, tiled[1])
	if #tiled == 0 then
		pending[id] = true
		announce()
	elseif s ~= nil then
		local main = tiled[1].layout
		local kept = { split = #tiled >= 2 and type(main) == "table" and main.perc_master or nil }
		for i, w in ipairs(tiled) do
			kept[i] = { address = w.address, size = w.size }
		end
		tiles.get()[id] = kept
		tiles.save()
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

-- workspace `id` (the active one without it) tiled whole, floated whole, or either: SUPER + T and the bar's glyph
local function on(f)
	return function(id)
		id = workspace(id)
		if id ~= nil then
			f(id)
		end
	end
end
M.tile_all = on(tile_all)
M.float_all = on(float_all)
M.toggle = on(function(id)
	if M.floats(id) then
		tile_all(id)
	else
		float_all(id)
	end
end)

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

-- a new window floats on a floating workspace (one the rules float stays as they made it): where its app's window
-- last floated, or past the cascade's last
hl.on("window.open", function(w)
	local ws = w and w.workspace
	if ws == nil or ws.id == nil or w.floating or w.pinned then
		announce()
		return
	end
	local floated, tiled = M.windows(ws.id, w.address)
	if #tiled == 0 and (#floated > 0 or pending[ws.id]) then
		pending[ws.id] = nil
		local s = screen.showing(ws.id, w)
		local b = s and M.recall(w, s)
		if b ~= nil then
			M.float(w, b.at, b.size)
			return
		elseif s ~= nil then
			local size, at = M.centre(s)
			local last = nil
			for _, o in ipairs(floated) do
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
-- a window closing: its place forgotten, kept for its app when it was one you floated
hl.on("window.close", function(w)
	if w ~= nil then
		if w.floating and tagged(w) then
			keep(w)
		end
		if boxes.get()[w.address] ~= nil or (w.floating and tagged(w)) then
			boxes.get()[w.address] = nil
			boxes.save()
		end
	end
	announce(w and w.address)
end)
-- a workspace gone (left empty): its tiles forgotten, and floating no more when it was switched while empty
hl.on("workspace.removed", function(ws)
	local id = ws and ws.id
	if id ~= nil and tiles.get()[id] ~= nil then
		tiles.get()[id] = nil
		tiles.save()
	end
	if id ~= nil and pending[id] then
		pending[id] = nil
		announce()
	end
end)

return M
