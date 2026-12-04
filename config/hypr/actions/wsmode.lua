-- Whether a workspace is tiled or floating: it follows its windows. All tiled: tiled; all floating: floating; some
-- of each: mixed. A window floats once dragged by its title bar and let go mid-screen (actions/snap.lua), with
-- SUPER + SHIFT + F or the title bar's float dot (actions/floating.lua); it tiles again let go on an edge of the
-- screen, by the same key or dot. Such a window carries the tag "floated" (Hyprland keeps tags through a reload).
-- The windows floating on their own aren't counted: the pinned popout, and the dialogs and apps the rules float
-- (config/rules.lua), so a file picker doesn't change a workspace. A tiled window Hyprland floats for a drag
-- (actions/windrag.lua tells which) counts as tiled until it's let go.
-- The switch, SUPER + CTRL + F and the glyph after the bar's workspace dots (quickshell/services/windows/WsMode.qml):
-- a tiled or mixed workspace (the bar shows both tiled) floats whole, its tiled windows at the floating size
-- (SUPER + SHIFT + F's) in a cascade centred on the screen, each OFFSET px right of and below the one before, the main
-- window at the back; a floating one tiles whole. Switched while empty, it's floating until a window opens there, or until it's gone (left empty).
-- A new window joins its workspace: it floats on a floating one, at the floating size, OFFSET past the floating
-- window furthest down the cascade (centred when there's none, or no room past it); it tiles otherwise.
-- The bar is told at each change as a custom event, "wsmode,<id>,<id>...": the floating workspaces (it shows a mixed
-- one tiled, as the switch treats it).
local screen = require("lib.screen")

local M = {}

M.TAG = "floated"
M.OFFSET = 32 -- px between the windows of a cascade

local held = nil -- the address of the tiled window Hyprland floated for a drag

-- whether `w`, just floated, is a tiled window Hyprland floated for a drag: actions/windrag.lua's
function M.lifted(_)
	return false
end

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

-- the drag of the window Hyprland floated for it is over
function M.release()
	if held ~= nil then
		held = nil
		announce()
	end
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
-- switch made tiles again as it was, the window at its back the main one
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
			hl.dispatch(hl.dsp.window.float({ window = w, action = "disable" }))
		end
	end)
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
		announce()
	elseif s ~= nil then
		local size, at = M.centre(s)
		local shift = (#tiled - 1) / 2
		hushed(function()
			for i, w in ipairs(tiled) do
				local k = (i - 1 - shift) * M.OFFSET
				M.float(w, { x = at.x + k, y = at.y + k }, size)
			end
		end)
	end
end

-- SUPER + CTRL + F and the bar's glyph: a floating workspace tiles, a tiled or mixed one floats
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

-- a window tiled again, by whatever means, isn't one you floated any more; one Hyprland floats for a drag is held
hl.on("window.update_state", function(w, changes)
	if w ~= nil and changes.float == true and M.lifted(w) then
		held = w.address
	elseif w ~= nil and changes.float == false then
		if w.address == held then
			held = nil
		end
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
