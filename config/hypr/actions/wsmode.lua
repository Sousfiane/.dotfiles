-- Whether a workspace is floating: it is while it has a window you floated, tiled ones beside it or not. Nothing to
-- set: it follows the windows. A window you floated carries the tag "floated" (Hyprland keeps tags through a reload),
-- given wherever it comes out of the layout:
--   dragged by its title bar (actions/snap.lua), SUPER + SHIFT + F and the title bar's float dot (actions/floating.lua)
-- The windows floating on their own aren't counted: the pinned popout, and the dialogs and apps the rules float
-- (config/rules.lua), so a file picker doesn't make a workspace floating. New windows tile, floating workspace or not.
-- Tiled again (SUPER + SHIFT + F, the float dot, or all of them with tile_all), a window loses the tag.
-- The bar shows it by the glyph after the workspace dots, whose click tiles them all again
-- (quickshell/services/windows/WsMode.qml): told at each change as a custom event, "wsmode,<id>=float,...".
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

-- the windows you floated on workspace `id`, but `gone` (a window closing, still listed)
local function floated(id, gone)
	local out = {}
	for _, w in ipairs(hl.get_windows({ workspace = tostring(id), mapped = true })) do
		if w.floating and not w.pinned and tagged(w) and w.address ~= gone then
			out[#out + 1] = w
		end
	end
	return out
end

-- "tile" or "float"
function M.mode(id)
	return #floated(id) > 0 and "float" or "tile"
end

local told = nil -- the event last sent

-- tells the bar the floating workspaces: "wsmode,<id>=float,..." (`gone`: a window closing). `force`: even when
-- nothing changed, for the bar asking after a restart
function announce(gone, force)
	local ids = {}
	for _, w in ipairs(hl.get_windows({ mapped = true })) do
		local ws = w.workspace
		if ws ~= nil and ws.id ~= nil and w.floating and not w.pinned and tagged(w) and w.address ~= gone then
			ids[ws.id] = true
		end
	end
	local out = {}
	for id in pairs(ids) do
		out[#out + 1] = id .. "=float"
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

-- SUPER + CTRL + F and the bar's glyph: every window you floated on workspace `id` (the active one without it) tiled
-- again, in the order they float in
function M.tile_all(id)
	local ws = type(id) == "number" and hl.get_workspace(tostring(id)) or hl.get_active_workspace()
	if ws == nil or ws.id == nil then
		return
	end
	for _, w in ipairs(floated(ws.id)) do
		hl.dispatch(hl.dsp.window.float({ window = w, action = "disable" }))
	end
end

-- a window tiled again, by whatever means, isn't one you floated any more
hl.on("window.update_state", function(w, changes)
	if w ~= nil and changes.float == false then
		M.mark(w, false)
	end
	announce()
end)

hl.on("window.open", function()
	announce()
end)
hl.on("window.move_to_workspace", function()
	announce()
end)
hl.on("window.close", function(w)
	announce(w and w.address)
end)

return M
