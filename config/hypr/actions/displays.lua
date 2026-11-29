-- The screens' settings: what config/monitors.lua sets, with what was changed in Quickshell on top: its displays panel
-- (SUPER + O), or the hub's settings. The changes are kept in ~/.local/state/hypr/displays, one screen a line (output, then key=value, by tabs),
-- so a reload leaves them as they are; a screen without a line is as config/monitors.lua has it. The greeter's home
-- has no such file: the login screen is always plain config/monitors.lua.
--
-- A change that could leave no screen one can read is a trial: it goes back by itself after TRIAL seconds unless
-- it's kept. That's counted here, not in the panel, which may be on the very screen that went black. A reload during
-- a trial ends it too: a trial is never in the file. Quickshell is told through custom events (hl.dsp.event):
--   displays,trial,SECONDS   something is on trial
--   displays,done            kept, gone back, or changed without a trial
--
-- The screens are placed side by side, in the order they're defined. A screen that's off keeps its room only when it's
-- left of all those that are on: there the others needn't move, and between two it would be a gap the cursor can't
-- cross. Moving and rotating a screen doesn't blink it; another mode or scale does (MonitorRule.cpp, compare()).
--
-- The main screen is where the cursor starts (cursor:default_monitor) and what X11 apps and games take as the primary
-- one. Which is kept in ~/.local/state/hypr/main when it isn't the one config/monitors.lua says.
local M = {}

local state = require("lib.state")

local TRIAL = 15
local STATE = state.DIR .. "displays"

local screens = {} -- in order: { output, mode, scale, room, position, main, off, toggle } (define())
local saved = {} -- output -> its changes: { mode, scale, transform, vrr, disabled }
local trial = nil -- { output, want }, what's tried instead of its saved changes
local sent = {} -- output -> its rule as last given to Hyprland: { text, vrr }

---------- the file ----------

local function read()
	local file = io.open(STATE, "r")
	if file == nil then
		return
	end
	for line in file:lines() do
		local output, rest = line:match("^([^\t]+)\t(.+)$")
		if output ~= nil then
			local want = {}
			for key, value in rest:gmatch("(%l+)=([^\t]+)") do
				if value == "true" then
					want[key] = true
				else
					want[key] = key == "mode" and value or tonumber(value)
				end
			end
			saved[output] = want
		end
	end
	file:close()
end

-- to another file then renamed, so it's never half written
local function write()
	local lines = {}
	for output, want in pairs(saved) do
		local fields = { output }
		for key, value in pairs(want) do
			fields[#fields + 1] = key .. "=" .. tostring(value)
		end
		lines[#lines + 1] = table.concat(fields, "\t") .. "\n"
	end
	local file = state.writer("displays.new")
	if file ~= nil then
		file:write(table.concat(lines))
		file:close()
		os.rename(STATE .. ".new", STATE)
	end
end

---------- what each screen should be ----------

local function screen(output)
	for _, s in ipairs(screens) do
		if s.output == output then
			return s
		end
	end
	-- one config/monitors.lua doesn't name: as its catch-all rule has it
	local s = { output = output, mode = "preferred", scale = "auto", position = "auto" }
	screens[#screens + 1] = s
	return s
end

-- the connected screens (on or off), without the one Hyprland makes up when there are none
local function connected()
	local list = {}
	for _, m in ipairs(hl.get_monitors({ all = true })) do
		if m.name ~= "FALLBACK" then
			list[#list + 1] = m
		end
	end
	return list
end

local function is(monitor, output)
	local desc = output:match("^desc:(.*)")
	if desc ~= nil then
		return monitor.description:sub(1, #desc) == desc
	end
	return monitor.name == output
end

-- A mode the screen doesn't list is forced by Hyprland, and may stay black: the list of a TV or a dock changes from
-- one plugging in to the next. With the screen not there, it can't be told.
local function offered(output, mode)
	for _, m in ipairs(connected()) do
		if is(m, output) then
			for _, available in ipairs(m.available_modes) do
				if ("%dx%d@%.2f"):format(available.width, available.height, available.refresh_rate) == mode then
					return true
				end
			end
			return #m.available_modes == 0
		end
	end
	return true
end

local function settings(s)
	local want = trial ~= nil and trial.output == s.output and trial.want or saved[s.output] or {}
	local off = want.disabled == true
	if s.off ~= nil then
		off = s.off()
	end
	return {
		mode = want.mode ~= nil and offered(s.output, want.mode) and want.mode or s.mode,
		scale = want.scale or s.scale,
		transform = want.transform or 0,
		vrr = want.vrr or 0,
		disabled = off,
	}
end

-- the room it takes, in layout pixels
local function width(s, set)
	local w, h = set.mode:match("^(%d+)x(%d+)")
	if w == nil then
		return s.room or 0
	end
	return math.floor((set.transform % 2 == 1 and h or w) / set.scale + 0.5)
end

-- Every connected screen is turned off (the one left on was unplugged, or is the TV, now off): the ones the panel
-- turned off come on after all, until there's another. Not the TV: the screens may just be asleep.
local function stranded(wanted)
	local any = false
	for _, m in ipairs(connected()) do
		any = true
		local off = false
		for _, s in ipairs(screens) do
			if is(m, s.output) then
				off = wanted[s.output].disabled
			end
		end
		if not off then
			return false
		end
	end
	return any
end

---------- applying it ----------

-- gives Hyprland the rules that changed
function M.apply()
	local wanted = {}
	for _, s in ipairs(screens) do
		wanted[s.output] = settings(s)
	end
	local rescue = stranded(wanted)
	local x, left = 0, true
	local again = {}
	for _, s in ipairs(screens) do
		local set = wanted[s.output]
		if rescue and s.off == nil then
			set.disabled = false
		end
		-- every field, each time: a rule leaves what it doesn't say as it was
		local rule = {
			output = s.output,
			mode = set.mode,
			position = s.position or ("%dx0"):format(x),
			scale = set.scale,
			transform = set.transform,
			vrr = set.vrr,
			-- Hyprland doesn't see a rule that differs only by its vrr. This has it see one: below 0 it's "as the
			-- screen says", whatever the number
			max_avg_luminance = -1 - set.vrr,
			disabled = set.disabled,
		}
		if s.position == nil and (left or not set.disabled) then
			x = x + width(s, set)
		end
		left = left and set.disabled
		local text = ("%s %s %s %d %d %s"):format(
			rule.mode,
			rule.position,
			rule.scale,
			rule.transform,
			rule.vrr,
			rule.disabled
		)
		local last = sent[s.output] or { vrr = 0 }
		if last.text ~= text then
			sent[s.output] = { text = text, vrr = set.vrr }
			hl.monitor(rule)
			if last.vrr ~= set.vrr then
				again[#again + 1] = { rule = rule, text = text }
			end
		end
	end
	-- vrr is looked at as a rule is given, before it's in use: given once more, unchanged, it's taken
	if #again > 0 then
		hl.timer(function()
			for _, a in ipairs(again) do
				if sent[a.rule.output].text == a.text then
					hl.monitor(a.rule)
				end
			end
		end, { timeout = 300, type = "oneshot" })
	end
end

---------- the main screen ----------

local function default_main()
	for _, s in ipairs(screens) do
		if s.main then
			return s.output
		end
	end
end

local function main()
	local file = io.open(state.DIR .. "main", "r")
	if file == nil then
		return default_main()
	end
	local output = file:read("*l")
	file:close()
	return output or default_main()
end

-- the one X11 is told: the main one, or while it's off the first that's on, left to right
local function primary(wanted)
	local on = hl.get_monitors()
	local order = { wanted }
	for _, s in ipairs(screens) do
		order[#order + 1] = s.output
	end
	for _, output in ipairs(order) do
		for _, m in ipairs(on) do
			if is(m, output) then
				return m.name
			end
		end
	end
end

-- XWayland forgets its primary as that screen goes, so it's told again at every change; only when it isn't already.
-- Not at the login screen, which has no X11 app.
local greeter = os.getenv("QS_GREETER_HOME") ~= nil
local telling = nil
local function set_main()
	local wanted = main()
	hl.config({ cursor = { default_monitor = wanted or "" } })
	if wanted == nil or greeter then
		return
	end
	if telling ~= nil then
		telling:set_enabled(false)
	end
	-- once XWayland has the screens as they are now
	telling = hl.timer(function()
		telling = nil
		local name = primary(wanted)
		if name ~= nil then
			hl.exec_cmd(
				("xrandr --query | grep -q '^%s connected primary' || xrandr --output '%s' --primary"):format(
					name,
					name
				)
			)
		end
	end, { timeout = 1000, type = "oneshot" })
end

local function tell(what)
	hl.dispatch(hl.dsp.event("displays," .. what))
end

---------- what config/monitors.lua calls ----------

-- A screen, left to right:
--   output, mode, scale   as in hl.monitor()
--   main                  true on the main one
--   room                  its width in the layout, when the mode is a word ("preferred")
--   off, toggle           for one turned on and off elsewhere (the TV): whether it's off, and what changes it
function M.define(s)
	screens[#screens + 1] = s
end

function M.load()
	read()
	for output in pairs(saved) do
		screen(output)
	end
	M.apply()
	set_main()
end

---------- what the panel calls ----------

local timer = nil

local function stop()
	trial = nil
	if timer ~= nil then
		timer:set_enabled(false)
		timer = nil
	end
end

function M.revert()
	if trial ~= nil then
		stop()
		M.apply()
	end
	tell("done")
end

-- "1920x1080@165" is "1920x1080@165.00"
local function same_mode(a, b)
	local size_a, rate_a = a:match("^(%d+x%d+)@([%d.]+)$")
	local size_b, rate_b = b:match("^(%d+x%d+)@([%d.]+)$")
	return size_a ~= nil and size_a == size_b and tonumber(rate_a) == tonumber(rate_b)
end

-- keeps only what isn't config/monitors.lua's own
local function keep(output, changes)
	local s = screen(output)
	if changes.mode ~= nil and same_mode(changes.mode, s.mode) then
		changes.mode = nil
	end
	if changes.scale == s.scale then
		changes.scale = nil
	end
	for _, key in ipairs({ "transform", "vrr" }) do
		if changes[key] == 0 then
			changes[key] = nil
		end
	end
	if not changes.disabled then
		changes.disabled = nil
	end
	saved[output] = next(changes) ~= nil and changes or nil
	write()
end

function M.keep()
	if trial ~= nil then
		local t = trial
		stop()
		keep(t.output, t.want)
		M.apply()
	end
	tell("done")
end

local function try(output, want)
	stop()
	screen(output)
	trial = { output = output, want = want }
	M.apply()
	-- counted once the change is made: it can freeze everything for seconds (NVIDIA's flip timeouts)
	timer = hl.timer(function()
		timer = hl.timer(M.revert, { timeout = TRIAL * 1000, type = "oneshot" })
		tell("trial," .. TRIAL)
	end, { timeout = 200, type = "oneshot" })
end

local function changed(output, changes)
	local want = {}
	for key, value in pairs(saved[output] or {}) do
		want[key] = value
	end
	for key, value in pairs(changes) do
		want[key] = value
	end
	return want
end

-- { mode = "1920x1080@165.00", scale = 1, transform = 0, vrr = 0 }, any of them, on trial
function M.set(output, changes)
	try(output, changed(output, changes))
end

-- back to config/monitors.lua's, on trial
function M.reset(output)
	try(output, {})
end

-- On at once. Off at once too when the panel is on another screen (`sure`): that one can be seen. Else on trial, as
-- what's left might be a TV on standby. Never the last one.
function M.power(output, on, sure)
	stop()
	local s = screen(output)
	local others = false
	for _, m in ipairs(connected()) do
		others = others or (m.enabled and not is(m, output))
	end
	if s.toggle ~= nil then
		if (on or others) and s.off() == on then
			s.toggle() -- applies it
		else
			M.apply()
		end
	elseif not on and others and not sure then
		try(output, changed(output, { disabled = true }))
		return
	else
		if on or others then
			keep(output, changed(output, { disabled = not on }))
		end
		M.apply()
	end
	tell("done")
end

-- the main screen, at once
function M.main(output)
	if output == default_main() then
		os.remove(state.DIR .. "main")
	else
		local file = state.writer("main")
		if file ~= nil then
			file:write(output .. "\n")
			file:close()
		end
	end
	set_main()
	tell("done")
end

---------- screens coming and going ----------

local function recheck()
	hl.timer(function()
		M.apply()
		set_main()
	end, { timeout = 300, type = "oneshot" })
end

hl.on("hyprland.start", recheck)
hl.on("monitor.added", recheck)
hl.on("monitor.removed", recheck)

return M
