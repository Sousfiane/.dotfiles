-- The screens: no screen is named in the config. Each is set up in Quickshell, its displays panel (SUPER + O) or the
-- hub's settings, and kept in ~/.local/state/hypr/displays, one screen a line, left to right: its output (how a rule
-- names it, "desc:" and its make, model and serial when that's unique, else its port), then key=value, by tabs:
--   mode, scale, transform, vrr, disabled   as in hl.monitor(); without them, its preferred mode at Hyprland's scale, turned on
-- A screen the file doesn't name is put right of those it names, by port. So any machine, any screen, works as it
-- comes, and a cable moved to another port keeps its screen's settings.
--
-- A change that could leave no screen one can read is a trial: it goes back by itself after TRIAL seconds unless
-- it's kept. That's counted here, not in the panel, which may be on the very screen that went black. A reload during
-- a trial ends it too: a trial is never in the file. Quickshell is told through custom events (hl.dsp.event):
--   displays,trial,SECONDS   something is on trial
--   displays,done            kept, gone back, or changed without a trial
--
-- The screens are placed side by side, in their order. A screen that's off keeps its room only when it's left of all
-- those that are on: there the others needn't move, and between two it would be a gap the cursor can't cross. Moving
-- and rotating a screen doesn't blink it; another mode or scale does (MonitorRule.cpp, compare()).
--
-- The main screen is where the cursor starts (cursor:default_monitor) and what X11 apps and games take as the primary
-- one, kept in ~/.local/state/hypr/main. None set: Hyprland's choice.
--
-- The login screen (greeter.lua) reads the user's files, never writes them.
local M = {}

local state = require("lib.state")

local TRIAL = 15
-- ms: screens turned off stay off this long after a screen went, and a screen gone keeps its room (rescuing, hold)
local GRACE = 20000

local greeter = os.getenv("QS_GREETER_HOME") ~= nil
local DIR = greeter and os.getenv("QS_GREETER_HOME") .. "/.local/state/hypr/" or state.DIR

local screens = {} -- in order, left to right: { output, want = { mode, scale, transform, vrr, disabled }, kept }
local trial = nil -- { output, want }, what's tried instead of its saved changes
local sent = {} -- output -> its rule as last given to Hyprland: { text, vrr }
local trial_timer = nil -- counts the trial down (try)
local overdue, waiting, lost = false, nil, false -- the screens turned off coming on (rescuing)
local room = {} -- output -> its width as last placed, while it's connected or held (hold)
local away = {} -- output -> the timer that ends its room
local telling = nil -- the timer that tells X11 its primary (set_main)

-- stops the timer `t`, if there is one; nil, for the variable that held it
local function cancel(t)
	if t ~= nil then
		t:set_enabled(false)
	end
	return nil
end

---------- the file ----------

local function find(output)
	for _, s in ipairs(screens) do
		if s.output == output then
			return s
		end
	end
end

local function read()
	screens = {}
	for line in (state.read("displays", DIR) or ""):gmatch("[^\n]+") do
		local output, rest = line:match("^([^\t]+)(.*)$")
		if output ~= nil and find(output) == nil then
			local want = {}
			for key, value in rest:gmatch("(%l+)=([^\t]+)") do
				if value == "true" then
					want[key] = true
				else
					want[key] = key == "mode" and value or tonumber(value)
				end
			end
			screens[#screens + 1] = { output = output, want = want, kept = true }
		end
	end
end

-- to another file then renamed, so it's never half written. Keys sorted, so the same setup is the same file.
local function write()
	if greeter then
		return
	end
	local lines = {}
	for _, s in ipairs(screens) do
		if s.kept then
			local keys = {}
			for key in pairs(s.want) do
				keys[#keys + 1] = key
			end
			table.sort(keys)
			local fields = { s.output }
			for _, key in ipairs(keys) do
				fields[#fields + 1] = key .. "=" .. tostring(s.want[key])
			end
			lines[#lines + 1] = table.concat(fields, "\t") .. "\n"
		end
	end
	if state.write("displays.new", table.concat(lines)) then
		os.rename(state.DIR .. "displays.new", state.DIR .. "displays")
	end
end

---------- the connected screens ----------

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

local function live(output)
	for _, m in ipairs(connected()) do
		if is(m, output) then
			return m
		end
	end
end

-- how a screen is named: by its description, unless another screen has the same (no serial), then by its port.
-- Quickshell names it the same way (services/hardware/Displays.qml).
local function name_of(m, all)
	if m.description == "" then
		return m.name
	end
	for _, o in ipairs(all) do
		if o ~= m and o.description:sub(1, #m.description) == m.description then
			return m.name
		end
	end
	return "desc:" .. m.description
end

local function screen(output)
	local s = find(output)
	if s == nil then
		s = { output = output, want = {}, kept = false }
		screens[#screens + 1] = s
	end
	return s
end

-- the connected screens the file doesn't name, after those it does, by port
local function adopt()
	local all, new = connected(), {}
	for _, m in ipairs(all) do
		local known = false
		for _, s in ipairs(screens) do
			known = known or is(m, s.output)
		end
		if not known then
			new[#new + 1] = m
		end
	end
	table.sort(new, function(a, b)
		return a.name < b.name
	end)
	for _, m in ipairs(new) do
		screen(name_of(m, all))
	end
end

---------- what each screen should be ----------

local function mode_text(m)
	return ("%dx%d@%.2f"):format(m.width, m.height, m.refresh_rate)
end

-- A mode the screen doesn't list is forced by Hyprland, and may stay black: the list of a TV or a dock changes from
-- one plugging in to the next. With the screen not there, it can't be told.
local function offered(output, mode)
	local m = live(output)
	if m == nil or #m.available_modes == 0 then
		return true
	end
	for _, available in ipairs(m.available_modes) do
		if mode_text(available) == mode then
			return true
		end
	end
	return false
end

local function settings(s)
	local want = trial ~= nil and trial.output == s.output and trial.want or s.want
	return {
		mode = want.mode ~= nil and offered(s.output, want.mode) and want.mode or "preferred",
		scale = want.scale or "auto",
		transform = want.transform or 0,
		vrr = want.vrr or 0,
		disabled = want.disabled == true,
	}
end

-- the room it takes, in layout pixels: its preferred mode is the first it lists, Hyprland's scale the one it has
local function width(set, m)
	local w, h = set.mode:match("^(%d+)x(%d+)")
	if w == nil then
		local first = m.available_modes[1]
		w, h = first and first.width or m.width or 0, first and first.height or m.height or 0
	end
	local scale = set.scale
	if scale == "auto" then
		scale = m.enabled and m.scale or 1
	end
	return math.floor((set.transform % 2 == 1 and h or w) / scale + 0.5)
end

-- Every connected screen is turned off (the one left on was unplugged): they come on after all, until there's
-- another. At once as Hyprland starts or reloads; after a screen went, not before GRACE: a DisplayPort screen waking
-- from standby is unplugged a few seconds (8 seen), all of them together at times. A screen turned on then and off
-- again as they come back cut the Wayland clients binding its output off (libwayland: "global wl_output is
-- unavailable"): the apps, the portals and XWayland.
local function stranded(wanted)
	local any = false
	for _, m in ipairs(connected()) do
		any = true
		for _, s in ipairs(screens) do
			if is(m, s.output) and not wanted[s.output].disabled then
				return false
			end
		end
	end
	return any
end

-- whether the screens turned off come on: stranded, at once when no screen went (`lost`), else GRACE ms without one
-- coming back. On, they stay on as screens go, till there's one that isn't turned off
local function rescuing(wanted)
	if not stranded(wanted) then
		overdue, lost, waiting = false, false, cancel(waiting)
		return false
	end
	if not lost then
		overdue = true
	end
	if not overdue and waiting == nil then
		waiting = hl.timer(function()
			waiting = nil
			overdue = true
			M.apply()
		end, { timeout = GRACE, type = "oneshot" })
	end
	return overdue
end

-- A screen gone keeps its room GRACE ms too, so the others don't move there and back as it blinks out (a DisplayPort
-- screen waking, its link dropping): moving them has every app redraw while the screens come and go. Back by then, it
-- comes back where it was. At once as Hyprland starts or reloads, nothing being held then.
local function hold(here)
	for output in pairs(room) do
		if here[output] ~= nil then
			away[output] = cancel(away[output])
		elseif away[output] == nil then
			away[output] = hl.timer(function()
				away[output], room[output] = nil, nil
				M.apply()
			end, { timeout = GRACE, type = "oneshot" })
		end
	end
end

---------- applying it ----------

-- gives Hyprland the rules that changed
function M.apply()
	adopt()
	local wanted, here = {}, {}
	for _, s in ipairs(screens) do
		wanted[s.output] = settings(s)
		here[s.output] = live(s.output)
	end
	local rescue = rescuing(wanted)
	hold(here)
	local x, left = 0, true
	local again = {}
	for _, s in ipairs(screens) do
		local set = wanted[s.output]
		if rescue then
			set.disabled = false
		end
		local m = here[s.output]
		local w = m ~= nil and width(set, m) or room[s.output]
		room[s.output] = w
		-- every field, each time: a rule leaves what it doesn't say as it was
		local rule = {
			output = s.output,
			mode = set.mode,
			-- not there nor held: placed when it is (monitor.added)
			position = w ~= nil and ("%dx0"):format(x) or "auto",
			scale = set.scale,
			transform = set.transform,
			vrr = set.vrr,
			-- Hyprland doesn't see a rule that differs only by its vrr. This has it see one: below 0 it's "as the
			-- screen says", whatever the number
			max_avg_luminance = -1 - set.vrr,
			disabled = set.disabled,
		}
		if w ~= nil then
			if left or not set.disabled then
				x = x + w
			end
			left = left and set.disabled
		end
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

local function main()
	return state.line("main", DIR)
end

-- the one X11 is told: the main one, or while it's off the first that's on, left to right
local function primary(chosen)
	local on = hl.get_monitors()
	local order = { chosen }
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
local function set_main()
	local chosen = main()
	hl.config({ cursor = { default_monitor = chosen or "" } })
	if chosen == nil or greeter then
		return
	end
	telling = cancel(telling)
	-- once XWayland has the screens as they are now
	telling = hl.timer(function()
		telling = nil
		local name = primary(chosen)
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

function M.load()
	read()
	M.apply()
	set_main()
end

---------- what the panel calls ----------

local function stop()
	trial, trial_timer = nil, cancel(trial_timer)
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

-- keeps what isn't the screen's own: its preferred mode (the first it lists), no rotation, no VRR, on
local function keep(output, changes)
	local s = screen(output)
	local m = live(output)
	if changes.mode ~= nil and m ~= nil and m.available_modes[1] ~= nil then
		if same_mode(changes.mode, mode_text(m.available_modes[1])) then
			changes.mode = nil
		end
	end
	for _, key in ipairs({ "transform", "vrr" }) do
		if changes[key] == 0 then
			changes[key] = nil
		end
	end
	if not changes.disabled then
		changes.disabled = nil
	end
	s.want = changes
	s.kept = true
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
	trial_timer = hl.timer(function()
		trial_timer = hl.timer(M.revert, { timeout = TRIAL * 1000, type = "oneshot" })
		tell("trial," .. TRIAL)
	end, { timeout = 200, type = "oneshot" })
end

local function changed(output, changes)
	local want = {}
	for key, value in pairs(screen(output).want) do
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

-- back to the screen's own settings, on trial
function M.reset(output)
	try(output, {})
end

-- On at once. Off at once too when the panel is on another screen (`sure`): that one can be seen. Else on trial, as
-- what's left might be a TV on standby. Never the last one.
function M.power(output, on, sure)
	stop()
	local others = false
	for _, m in ipairs(connected()) do
		others = others or (m.enabled and not is(m, output))
	end
	if not on and others and not sure then
		try(output, changed(output, { disabled = true }))
		return
	end
	if on or others then
		keep(output, changed(output, { disabled = not on }))
	end
	M.apply()
	tell("done")
end

-- the main screen, at once
function M.main(output)
	if not greeter then -- the login screen never writes the user's files
		state.write("main", output .. "\n")
	end
	set_main()
	tell("done")
end

-- to place `index` (from 1) among the connected screens, left to right, at once: moving doesn't blink a screen.
-- The screens not connected keep their place between the others.
function M.move(output, index)
	stop()
	adopt()
	local here = {}
	for _, s in ipairs(screens) do
		if live(s.output) ~= nil then
			here[#here + 1] = s
		end
	end
	local moving = nil
	for i, s in ipairs(here) do
		if s.output == output then
			moving = table.remove(here, i)
			break
		end
	end
	if moving ~= nil then
		table.insert(here, math.max(1, math.min(index, #here + 1)), moving)
		local k = 0
		for i, s in ipairs(screens) do
			if live(s.output) ~= nil then
				k = k + 1
				screens[i] = here[k]
			end
		end
		-- all of them, or the next to come would be put between
		for _, s in ipairs(here) do
			s.kept = true
		end
		write()
		M.apply()
	end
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
hl.on("monitor.removed", function()
	lost = true
	recheck()
end)

return M
