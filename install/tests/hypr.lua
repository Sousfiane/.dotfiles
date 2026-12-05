-- See hypr.sh. Prints what isn't as it should be; exit 1 when something isn't.
local CONFIG = arg[1]
local HOME = os.getenv("HOME")
package.path = CONFIG .. "/?.lua;" .. package.path

local failed, count, title = 0, 0, ""

local function case(name)
	title = name
end

local function same(got, wanted, what)
	count = count + 1
	if got ~= wanted then
		failed = failed + 1
		print(("  %s: %s\n    is      %s\n    should be %s"):format(title, what, tostring(got), tostring(wanted)))
	end
end

local function write(path, text)
	os.execute("mkdir -p '" .. path:match("(.*)/") .. "'")
	local file = assert(io.open(path, "w"))
	file:write(text)
	file:close()
end

-- "" when it isn't there
local function read(path)
	local file = io.open(path, "r")
	if file == nil then
		return ""
	end
	local text = file:read("a")
	file:close()
	return text
end

-- a new Lua state as Hyprland makes one at each load: the modules read again, nothing kept but the files
local function forget()
	for name in pairs(package.loaded) do
		if name:match("^actions%.") or name:match("^config%.") or name:match("^lib%.") then
			package.loaded[name] = nil
		end
	end
end

---------- the screens ----------

-- made up: the config names none, these only stand for what Hyprland reports
local ASUS = "desc:Acme Fast 165"
local IIYAMA = "desc:Acme Office 60"
local TV = "desc:Acme Big TV"
local STATE = HOME .. "/.local/state/hypr/"

local monitors, rules, timers, events, commands, handlers

local function screen(name, output, on, modes)
	local list = {}
	for _, m in ipairs(modes) do
		list[#list + 1] = { width = m[1], height = m[2], refresh_rate = m[3] }
	end
	return { name = name, description = output:sub(6), enabled = on, available_modes = list }
end

local function plug()
	monitors = {
		screen("HDMI-A-1", TV, false, { { 3840, 2160, 60 }, { 1920, 1080, 119.88 } }),
		screen("DP-1", ASUS, true, { { 1920, 1080, 60 }, { 1920, 1080, 165.004 }, { 1280, 720, 60 } }),
		screen("DP-2", IIYAMA, true, { { 1920, 1080, 60 } }),
	}
end

-- loads config/monitors.lua, as a start or a reload does
local function load()
	forget()
	rules, timers, events, commands, handlers = {}, {}, {}, {}, {}
	hl = {
		monitor = function(rule)
			rules[rule.output] = rule
			for _, m in ipairs(monitors) do
				if rule.output == "desc:" .. m.description or rule.output == m.name then
					m.enabled = not rule.disabled
				end
			end
		end,
		get_monitors = function(options)
			if options ~= nil and options.all then
				return monitors
			end
			local on = {}
			for _, m in ipairs(monitors) do
				if m.enabled then
					on[#on + 1] = m
				end
			end
			return on
		end,
		config = function(c)
			hl.configured = c
		end,
		on = function(name, f)
			handlers[name] = handlers[name] or {}
			table.insert(handlers[name], f)
		end,
		dispatch = function() end,
		exec_cmd = function(cmd)
			commands[#commands + 1] = cmd
		end,
		dsp = {
			event = function(e)
				events[#events + 1] = e
			end,
			exec_cmd = function(cmd)
				commands[#commands + 1] = cmd
			end,
		},
		timer = function(f, options)
			local t = { f = f, on = true, ms = options.timeout }
			function t:set_enabled(on)
				self.on = on
			end
			timers[#timers + 1] = t
			return t
		end,
	}
	require("config.monitors")
	return require("actions.displays")
end

-- runs the timers of `ms`
local function pass(ms)
	local due = {}
	for _, t in ipairs(timers) do
		if t.on and t.ms == ms then
			due[#due + 1] = t
		end
	end
	for _, t in ipairs(due) do
		t.on = false
		t.f()
	end
end

-- Hyprland's event `name`, and what it has displays.lua do 300 ms later
local function emit(name)
	for _, f in ipairs(handlers[name] or {}) do
		f()
	end
	pass(300)
end

-- "1920x1080@165 1920x0 s1 t0 v0 on"
local function rule(output)
	local r = rules[output]
	return ("%s %s s%s t%s v%s %s"):format(
		r.mode,
		r.position,
		r.scale,
		r.transform,
		r.vrr,
		r.disabled and "off" or "on"
	)
end

-- as set up in the panel: the TV left, off, then the 165 Hz one (the main one), then the other
local SETUP = TV
	.. "\tdisabled=true\tscale=2\n"
	.. ASUS
	.. "\tmode=1920x1080@165.00\tscale=1\n"
	.. IIYAMA
	.. "\tscale=1\n"

local function fresh(setup)
	os.remove(STATE .. "main")
	os.remove(STATE .. "displays")
	if setup ~= false then
		write(STATE .. "displays", SETUP)
		write(STATE .. "main", ASUS .. "\n")
	end
	plug()
	return load()
end

local ASUS_DEFAULT, IIYAMA_DEFAULT = "1920x1080@165.00 1920x0 s1 t0 v0 on", "preferred 3840x0 s1 t0 v0 on"

case("nothing set up")
local d = fresh(false)
same(rule(ASUS), "preferred 0x0 sauto t0 v0 on", "by port: first")
same(rule(IIYAMA), "preferred 1920x0 sauto t0 v0 on", "then")
same(rule(TV), "preferred 3840x0 sauto t0 v0 on", "the TV, on like the others")
same(hl.configured.cursor.default_monitor, "", "no main one")
same(read(STATE .. "displays"), "", "nothing written")

case("two of a screen without a serial")
fresh(false)
monitors[3].description = ASUS:sub(6)
d = load()
same(rules["DP-1"] ~= nil and rules["DP-2"] ~= nil, true, "named by their port")

case("screens, as set up")
d = fresh()
same(rule(TV), "preferred 0x0 s2 t0 v0 off", "the TV, off, keeps its room")
same(rule(ASUS), ASUS_DEFAULT, "the 165 Hz one")
same(rule(IIYAMA), IIYAMA_DEFAULT, "the other")
same(hl.configured.cursor.default_monitor, ASUS, "the main one")

case("a change without an answer")
d.set(ASUS, { mode = "1280x720@60.00" })
same(rule(ASUS), "1280x720@60.00 1920x0 s1 t0 v0 on", "tried")
same(rule(IIYAMA), "preferred 3200x0 s1 t0 v0 on", "its neighbour follows")
same(#events, 0, "not counted before it's made")
pass(200)
same(events[1], "displays,trial,15", "told")
pass(15000)
same(rule(ASUS), ASUS_DEFAULT, "back")
same(rule(IIYAMA), IIYAMA_DEFAULT, "its neighbour too")
same(read(STATE .. "displays"), SETUP, "nothing kept")

case("a change kept")
d.set(ASUS, { mode = "1280x720@60.00", vrr = 2 })
d.keep()
pass(15000)
same(rule(ASUS), "1280x720@60.00 1920x0 s1 t0 v2 on", "stays")
same(rules[ASUS].max_avg_luminance, -3, "its vrr is a change Hyprland sees")
d = load()
same(rule(ASUS), "1280x720@60.00 1920x0 s1 t0 v2 on", "after a reload")

case("back to the default")
d.reset(ASUS)
same(rule(ASUS), "preferred 1920x0 sauto t0 v0 on", "tried")
d.revert()
same(rule(ASUS), "1280x720@60.00 1920x0 s1 t0 v2 on", "given up")
d.reset(ASUS)
d.keep()
same(read(STATE .. "displays"):match("\n([^\n]+)"), ASUS, "kept: only its place")

case("the preferred mode, picked by hand")
d = fresh()
d.set(ASUS, { mode = "1920x1080@60.00" })
d.keep()
same(read(STATE .. "displays"):match("\n([^\n]+)"), ASUS .. "\tscale=1", "isn't a change")

case("a mode the screen doesn't list")
d = fresh()
d.set(ASUS, { mode = "1920x1080@240.00" })
same(rule(ASUS), "preferred 1920x0 s1 t0 v0 on", "isn't forced")
d.revert()

case("a reload during a trial")
d.set(ASUS, { scale = 2 })
d = load()
same(rule(ASUS), ASUS_DEFAULT, "ends it")

case("another screen off")
d = fresh()
d.power(IIYAMA, false, true)
same(rule(IIYAMA):match("%a+$"), "off", "at once")
same(read(STATE .. "displays"):match("[^\n]+\n$"), IIYAMA .. "\tdisabled=true\tscale=1\n", "kept")
d.power(ASUS, false, true)
same(rule(ASUS), ASUS_DEFAULT, "never the last one")
d.power(IIYAMA, true, true)
same(rule(IIYAMA), IIYAMA_DEFAULT, "on again")
same(read(STATE .. "displays"), SETUP, "as it was")

case("the panel's own screen off")
d.power(ASUS, false, false)
same(rule(ASUS):match("%a+$"), "off", "on trial")
pass(200)
pass(15000)
same(rule(ASUS), ASUS_DEFAULT, "back")

case("only the TV on")
d = fresh()
d.power(TV, true, true)
same(read(STATE .. "displays"):match("^[^\n]+"), TV .. "\tscale=2", "on: kept")
d.power(ASUS, false, true)
d.power(IIYAMA, false, true)
same(rule(ASUS):match("%a+$") .. rule(IIYAMA):match("%a+$"), "offoff", "the others off")
d.power(TV, false, true)
same(rule(TV):match("%a+$"), "on", "never the last one")
table.remove(monitors, 1)
emit("monitor.removed")
same(rule(ASUS):match("%a+$") .. rule(IIYAMA):match("%a+$"), "offoff", "unplugged: not at once")
pass(20000)
same(rule(ASUS):match("%a+$") .. rule(IIYAMA):match("%a+$"), "onon", "unplugged: the others come back")

case("screens waking from standby")
d = fresh()
local asus, iiyama = monitors[2], monitors[3]
monitors[2], monitors[3] = nil, nil
emit("monitor.removed")
emit("monitor.removed")
same(rule(TV):match("%a+$"), "off", "unplugged a moment: the TV stays off")
monitors[2], monitors[3] = asus, iiyama
emit("monitor.added")
emit("monitor.added")
pass(20000)
same(rule(TV):match("%a+$"), "off", "back: still off")
monitors[2], monitors[3] = nil, nil
emit("monitor.removed")
emit("monitor.removed")
pass(20000)
same(rule(TV):match("%a+$"), "on", "gone for good: on")
monitors[2], monitors[3] = asus, iiyama
emit("monitor.added")
same(rule(TV):match("%a+$"), "off", "back: off again")

case("a screen blinking out")
d = fresh()
asus = monitors[2]
table.remove(monitors, 2)
emit("monitor.removed")
same(rule(IIYAMA), IIYAMA_DEFAULT, "gone a moment: the others stay")
same(rule(ASUS), ASUS_DEFAULT, "its own place kept")
table.insert(monitors, 2, asus)
emit("monitor.added")
pass(20000)
same(rule(IIYAMA), IIYAMA_DEFAULT, "back: nothing moved")
same(rule(ASUS), ASUS_DEFAULT, "back where it was")
table.remove(monitors, 2)
emit("monitor.removed")
pass(20000)
same(rule(IIYAMA), "preferred 1920x0 s1 t0 v0 on", "gone for good: the others close up")
same(rule(ASUS), "1920x1080@165.00 auto s1 t0 v0 on", "placed as it comes")
table.insert(monitors, 2, asus)
emit("monitor.added")
same(rule(ASUS), ASUS_DEFAULT, "plugged again: back in its place")
same(rule(IIYAMA), IIYAMA_DEFAULT, "the others make room")

case("starting with only screens turned off")
os.remove(STATE .. "main")
write(STATE .. "displays", SETUP)
monitors = { screen("HDMI-A-1", TV, false, { { 3840, 2160, 60 } }) }
d = load()
emit("hyprland.start")
same(rule(TV):match("%a+$"), "on", "on at once")
monitors[2] = screen("DP-9", "desc:Acme Spare", false, { { 1920, 1080, 60 } })
d.set("desc:Acme Spare", { disabled = true })
d.keep()
monitors[2] = nil
emit("monitor.removed")
same(rule(TV):match("%a+$"), "on", "a screen going doesn't turn it off")
plug()
emit("monitor.added")
same(rule(TV):match("%a+$"), "off", "the others back: off")

case("an off screen between two")
d = fresh()
d.power(TV, true, true)
d.power(ASUS, false, true)
same(rule(IIYAMA), "preferred 1920x0 s1 t0 v0 on", "leaves no gap")

case("moving a screen")
d = fresh()
d.move(IIYAMA, 1)
same(rule(IIYAMA), "preferred 0x0 s1 t0 v0 on", "first")
same(rule(TV), "preferred 1920x0 s2 t0 v0 off", "the TV, off between two: no room")
same(rule(ASUS), "1920x1080@165.00 1920x0 s1 t0 v0 on", "next to it")
same(read(STATE .. "displays"):match("^[^\t]+"), IIYAMA, "kept")
d = load()
same(rule(IIYAMA), "preferred 0x0 s1 t0 v0 on", "after a reload")

case("a screen not set up")
d = fresh()
monitors[#monitors + 1] = screen("DP-9", "desc:Acme New 1", true, { { 2560, 1440, 60 } })
d.apply()
same(rule("desc:Acme New 1"), "preferred 5760x0 sauto t0 v0 on", "right of the others")
d.set("desc:Acme New 1", { scale = 1.5 })
d.keep()
d = load()
same(rule("desc:Acme New 1"), "preferred 5760x0 s1.5 t0 v0 on", "kept")
d.move("desc:Acme New 1", 2)
same(rule(ASUS), "1920x1080@165.00 3627x0 s1 t0 v0 on", "moved in")
monitors[#monitors] = nil
d = load()
same(rule("desc:Acme New 1"), "preferred auto s1.5 t0 v0 on", "unplugged: placed as it comes")
same(rule(ASUS), ASUS_DEFAULT, "the others close up")

case("the main screen")
d = fresh()
d.main(IIYAMA)
same(hl.configured.cursor.default_monitor, IIYAMA, "changed")
pass(1000)
same(commands[#commands]:match("%-%-output '(.-)'"), "DP-2", "X11 is told")
d.power(IIYAMA, false, true)
d = load()
pass(1000)
same(commands[#commands]:match("%-%-output '(.-)'"), "DP-1", "off: the first that's on")

case("the login screen")
d = fresh()
local user_home = HOME
os.getenv = (function(get)
	return function(name)
		if name == "QS_GREETER_HOME" then
			return user_home
		end
		return get(name)
	end
end)(os.getenv)
d = load()
same(rule(TV):match("%a+$"), "off", "the TV off, as set up")
same(rule(ASUS), ASUS_DEFAULT, "the user's setup")
same(hl.configured.cursor.default_monitor, ASUS, "and main screen")
d.power(IIYAMA, false, true)
same(read(STATE .. "displays"), SETUP, "never written")
os.getenv = (function(get)
	return function(name)
		if name == "QS_GREETER_HOME" then
			return nil
		end
		return get(name)
	end
end)(os.getenv)

---------- the mouse and keyboard ----------

case("input")
forget()
local input
hl = {
	config = function(c)
		input = c.input
	end,
	exec_cmd = function() end,
}
require("config.input")
same(input.kb_layout .. input.accel_profile, "frflat", "as input.lua has it")
local prefs = require("actions.input")
prefs.set("sensitivity", 0.3)
prefs.set("natural_scroll", true)
prefs.set("kb_layout", "us")
prefs.set("nonsense", 1)
forget()
require("config.input")
same(input.sensitivity, 0.3, "a number kept")
same(input.natural_scroll, true, "a yes kept")
same(input.kb_layout, "us", "a word kept")
same(input.nonsense, nil, "nothing it doesn't know")
require("actions.input").set("kb_layout", "fr")
same(read(STATE .. "input"):match("kb_layout"), nil, "the default isn't kept")
same(input.kb_layout, "fr", "and is back")

---------- the default apps ----------

case("default apps")
write(
	HOME .. "/.config/mimeapps.list",
	"[Added Associations]\nx-scheme-handler/https=wrong.desktop;\n[Default Applications]\n"
		.. "x-scheme-handler/https=org.mozilla.firefox.desktop;other.desktop\n"
)
write(
	HOME .. "/share/applications/org.mozilla.firefox.desktop",
	"[Desktop Action new]\nStartupWMClass=no\n[Desktop Entry]\nName=Firefox\nStartupWMClass=Firefox\n"
)
forget()
local windows, done = {}, nil
hl = {
	get_windows = function()
		return windows
	end,
	dispatch = function(action)
		done = action
	end,
	exec_cmd = function(cmd)
		done = cmd
	end,
	dsp = {
		focus = function(f)
			return f.window.title
		end,
	},
}
local apps = require("actions.apps")
apps.focus_or_open("x-scheme-handler/https", "zen.desktop")()
same(done, "uwsm-app -- 'org.mozilla.firefox.desktop'", "started when it isn't open")
apps.focus_or_open("inode/directory", "org.gnome.Nautilus.desktop")()
same(done, "uwsm-app -- 'org.gnome.Nautilus.desktop'", "without one, the fallback")
windows = {
	{ class = "firefox", title = "a", mapped = true, focus_history_id = 3 },
	{ class = "Firefox", title = "b", mapped = true, focus_history_id = 1 },
	{ class = "kitty", title = "c", mapped = true, focus_history_id = 0 },
}
apps.focus_or_open("x-scheme-handler/https", "zen.desktop")()
same(done, "b", "its last window, by its class")
windows[2].focus_history_id, windows[3].focus_history_id = 0, 1
apps.focus_or_open("x-scheme-handler/https", "zen.desktop")()
same(done, "a", "in front already: the next")

---------- dragging, the edges, floating workspaces ----------

case("dragging")
-- two 1920 x 1080 screens side by side, a 32 px bar on top and a 73 px dock below; workspace 1 on the left one
forget()
local done, told, laid = {}, {}, {}
local mfact = 0.5 -- master.mfact, as the stand-in has it
local windows = {}
local handlers = {}
local function monitor(x, ws)
	return {
		x = x,
		y = 0,
		width = 1920,
		height = 1080,
		scale = 1,
		transform = 0,
		reserved = { top = 32, right = 0, bottom = 73, left = 0 },
		active_workspace = { id = ws },
	}
end
hl = {
	on = function(name, f)
		handlers[name] = f
	end,
	get_monitors = function()
		return { monitor(0, 1), monitor(1920, 2) }
	end,
	get_windows = function()
		return windows
	end,
	get_workspace = function(id)
		return { id = tonumber(id) }
	end,
	config = function(c)
		if c.cursor then
			done.warps = c.cursor.no_warps
		end
		if c.master then
			mfact = c.master.mfact
		end
	end,
	get_config = function(key)
		local values = {
			["general.gaps_in"] = { top = 4, right = 4, bottom = 4, left = 4 },
			["general.gaps_out"] = { top = 8, right = 8, bottom = 8, left = 8 },
			["general.border_size"] = 1,
			["plugin.hyprbars.bar_height"] = 26,
			["master.mfact"] = mfact,
		}
		return values[key]
	end,
	dispatch = function(action)
		if type(action) == "table" then
			done[action.what] = action
			if action.what == "float" then
				action.window.floating = action.on
			elseif action.what == "tag" then
				action.window.tags = action.tag == "+floated" and { "floated" } or {}
			elseif action.what == "layout" then
				laid[#laid + 1] = action.msg
			elseif action.what == "at" and action.window ~= nil then
				action.window.at = { x = action.x, y = action.y }
			elseif action.what == "size" and action.window ~= nil then
				action.window.size = { x = action.x, y = action.y }
			end
		else
			told[#told + 1] = action
		end
	end,
	dsp = {
		event = function(e)
			return e
		end,
		layout = function(msg)
			return { what = "layout", msg = msg }
		end,
		window = {
			resize = function(r)
				return { what = "size", x = r.x, y = r.y, window = r.window }
			end,
			move = function(m)
				if m.workspace ~= nil then
					return { what = "to", window = m.window, workspace = m.workspace }
				end
				return { what = "at", x = m.x, y = m.y, window = m.window }
			end,
			float = function(f)
				return { what = "float", window = f.window, on = f.action == "enable" }
			end,
			tag = function(t)
				return { what = "tag", window = t.window, tag = t.tag }
			end,
		},
	},
}
local focused = nil -- the window focused, for the stand-in
hl.get_active_window = function()
	return focused
end
hl.dsp.focus = function(f)
	return { what = "focus", window = f.window }
end
local snap = require("actions.snap")
local wsmode = require("actions.wsmode")
local all = require("lib.screen").all()
local function at(x, y)
	return (snap.zone_at({ x = x, y = y }, all))
end
same(at(5, 500), "main", "the left screen's left edge: the main window")
same(at(1900, 200), "first", "its right edge, upper half, 20 px in: the top of the stack (another screen there)")
same(at(1850, 900), "last", "lower half, 70 px in: the bottom of the stack")
same(at(1800, 500), nil, "120 px in: not the edge")
same(at(1960, 500), "main", "the right screen's left edge, 40 px in: it touches the left one")
same(at(3830, 500), "first", "its own right edge, 10 px in: the top of the stack")
same(at(3780, 500), nil, "60 px in, nobody beside: not the edge")
same(at(960, 0), "tile", "the top's middle, on the bar")
same(at(960, 50), "tile", "just under the bar")
same(at(100, 10), nil, "the bar's left end: the workspace dots")

-- where master would put it: workspace 1, the room 8..1912 x 40..999
local function tiledwin(addr, x, y, w, h)
	return {
		address = addr,
		floating = false,
		pinned = false,
		tags = {},
		workspace = { id = 1 },
		at = { x = x, y = y },
		size = { x = w, y = h },
	}
end
local function place(slot, list)
	local p = snap.place(all[1], slot, list, {
		mfact = 0.5,
		gin = { top = 4, right = 4, bottom = 4, left = 4 },
		gout = { top = 8, right = 8, bottom = 8, left = 8 },
		border = 1,
	})
	return ("%d %d %d %d"):format(p.x, p.y, p.w, p.h)
end
same(place("first", {}), "8 40 1904 959", "nothing tiled: the whole room")
local main = tiledwin("0xa", 9, 69, 1902, 929)
same(place("main", { main }), "8 40 948 959", "one tiled: the main window's half, by mfact")
same(place("last", { main }), "964 40 948 959", "one tiled: the stack's half")
main.layout = { perc_master = 2 / 3 }
same(place("last", { main }), "1281 40 631 959", "one tiled, made wider (SUPER + R): its own share, not mfact")
main.layout = nil
main.size.x = 1262 -- the main window made wider: ⅔
local stacked = tiledwin("0xb", 1281, 69, 630, 929)
same(place("main", { main, stacked }), "8 40 1264 959", "the main window's width, as it is")
same(place("first", { main, stacked }), "1280 40 632 476", "two tiled: the top of a stack of two")
same(place("last", { main, stacked }), "1280 524 632 476", "and its bottom")

-- a floating window let go on the left edge: tiled, then made the main window
local win = { address = "0x1", floating = true, pinned = false, tags = { "floated" }, workspace = { id = 1 } }
win.at, win.size = { x = 600, y = 300 }, { x = 960, y = 540 }
main.size.x, stacked.at.x, stacked.size.x = 946, 965, 946
windows = { main, stacked, win }
local drag = { tiled = false, super = false, box = { at = win.at, size = win.size } }
snap.move(win, { x = 600, y = 500 }, drag)
snap.move(win, { x = 5, y = 500 }, drag)
same(told[#told], "snap,8,40,948,959", "the left edge: the main window's place shown")
win.floating = true
-- as Hyprland would tile it: the bottom of the stack
local unfloat = hl.dispatch
hl.dispatch = function(action)
	unfloat(action)
	if type(action) == "table" and action.what == "float" and not action.on then
		win.at, win.size = { x = 965, y = 700 }, { x = 946, y = 300 }
	end
end
snap.drop(win, { x = 5, y = 500 }, drag)
same(win.floating, false, "tiled")
same(table.concat(laid, " "), "swapwithmaster", "made the main window")
same(told[#told], "snap,none", "the place taken away")
same(done.warps, false, "the cursor left where it was let go, warps back on after")
same(done.to, nil, "on its own workspace: not moved")

-- the same window let go on the right edge's upper half, from the bottom of a stack of three
laid, win.floating = {}, true
local third = tiledwin("0xc", 965, 400, 946, 300)
windows = { main, stacked, third, win }
snap.drop(win, { x = 1900, y = 100 }, drag)
same(table.concat(laid, " "), "swapprev noloop swapprev noloop", "walked up to the top of the stack")

-- let go on the right screen's inner edge while Hyprland gave it to the left one's workspace: moved there
done, laid, win.floating = {}, {}, true
win.workspace = { id = 1 }
snap.drop(win, { x = 1960, y = 500 }, drag)
same(done.to and done.to.workspace, 2, "moved to the strip's workspace")

-- a tiled window dragged out by its title bar and let go in the middle: floating where it was
laid, done = {}, {}
win.floating = false
drag = { tiled = true, super = false, box = { at = { x = 600, y = 300 }, size = { x = 960, y = 540 } } }
snap.drop(win, { x = 900, y = 500 }, drag)
same(win.floating, true, "pulled out, let go in the middle: floats")
same(("%d %d %d %d"):format(done.at.x, done.at.y, done.size.x, done.size.y), "600 300 960 540", "where it was let go")
same(wsmode.floats(1), false, "floating beside tiled windows: tiled")

win.floating, win.tags = false, {}
snap.drop(win, { x = 300, y = 10 }, drag)
same(win.floating, false, "let go on the bar (to a workspace): tiled still")
drag.super = true
snap.drop(win, { x = 900, y = 500 }, drag)
same(win.floating, false, "dragged with SUPER: Hyprland's, left tiled")
drag.super, laid = false, {}
snap.drop(win, { x = 5, y = 500 }, drag)
same(win.floating, false, "pulled out and let go on an edge: tiled")

-- tiling again
win.floating = true
wsmode.mark(win, true)
same(wsmode.floats(1), false, "floated beside tiled windows: tiled")
wsmode.tile_all(1)
same(win.floating, false, "tile_all tiles it again")
handlers["window.update_state"](win, { float = false })
same(#win.tags, 0, "no longer one you floated")
same(told[#told], "wsmode,", "the bar told: no floating workspace")

win.floating, win.pinned, win.tags = true, true, { "floated" }
same(wsmode.floats(1), false, "the pinned popout doesn't count")
win.pinned = false

-- the switch: a tiled workspace floats whole, in a cascade centred on the screen
hl.get_active_monitor = function()
	return monitor(0, 1)
end
hl.dsp.window.center = function(c)
	return { what = "centre", window = c.window }
end
local function counting(list, state)
	local n = 0
	for _, w in ipairs(list) do
		n = n + ((w.floating == state) and 1 or 0)
	end
	return n
end
win.floating, win.tags = false, {}
windows = { main, stacked, third, win }
wsmode.toggle(1)
same(counting(windows, true), 4, "toggled: every window floats")
same(
	("%d %d %d %d"):format(main.at.x, main.at.y, done.size.x, done.size.y),
	"288 128 1280 720",
	"the main window at the back, top left of a cascade of three"
)
same(("%d %d"):format(win.at.x, win.at.y), "600 300", "the one floated before: back where it was, not in the cascade")
same(wsmode.floats(1), true, "all floating: floating")
same(told[#told], "wsmode,1", "the bar told")

-- a new window on a floating workspace floats, at the floating size, 32 px past the cascade's last
done = {}
local new = tiledwin("0xd", 0, 0, 100, 100)
new.monitor = monitor(0, 1)
windows[#windows + 1] = new
handlers["window.open"](new)
same(new.floating, true, "opened on a floating workspace: floats")
same(("%d %d"):format(done.size.x, done.size.y), "1280 720", "at the floating size")
same(("%d %d"):format(new.at.x, new.at.y), "320 160", "no room past the last one (the one back where it was): centred")

-- one snapped back in: mixed; the switch then tiles them all
new.floating = false
handlers["window.update_state"](new, { float = false })
same(told[#told], "wsmode,", "one tiled among floating ones: the bar told it's not floating")
wsmode.toggle(1)
same(counting(windows, true), 5, "toggled from mixed (shown tiled): every window floats")
wsmode.toggle(1)
same(counting(windows, false), 5, "toggled from floating: every window tiles")
for _, w in ipairs(windows) do
	handlers["window.update_state"](w, { float = false })
end
same(told[#told], "wsmode,", "all tiled: tiled, the bar told")

-- a new window on a tiled workspace tiles
local other = tiledwin("0xe", 0, 0, 100, 100)
windows[#windows + 1] = other
handlers["window.open"](other)
same(other.floating, false, "opened on a tiled workspace: tiles")

-- an empty workspace switched to floating: its first window floats
windows = {}
wsmode.toggle(3)
same(told[#told], "wsmode,3", "empty, switched: floating")
local first = tiledwin("0xf", 0, 0, 100, 100)
first.workspace = { id = 3 }
windows = { first }
handlers["window.open"](first)
same(first.floating, true, "its first window floats")

case("a drag on a mixed workspace")
-- Hyprland floats a tiled window as a drag begins, then focuses it: windrag.lua holds it as tiled at that focus, and
-- the bar, told of the float a moment later, never sees the workspace floating
local queued = {}
hl.timer = function(f)
	queued[#queued + 1] = f
end
local function moment()
	local now = queued
	queued = {}
	for _, f in ipairs(now) do
		f()
	end
end
local kept = tiledwin("0x21", 600, 300, 960, 540)
kept.floating, kept.tags = true, { "floated" }
local dragged = tiledwin("0x22", 9, 69, 1902, 929)
windows = { kept, dragged }
wsmode.announce()
same(told[#told], "wsmode,", "one floated, one tiled: mixed, not floating to the bar")
local before = #told
dragged.floating = true
handlers["window.update_state"](dragged, { float = true })
wsmode.hold(dragged.address) -- the drag's focus
moment()
same(told[#told], "wsmode,", "lifted for the drag: still not floating to the bar")
same(#told, before, "and not told anything meanwhile")
dragged.floating = false
handlers["window.update_state"](dragged, { float = false })
same(told[#told], "wsmode,", "tiled back at the drop")

dragged.floating = true
handlers["window.update_state"](dragged, { float = true })
same(told[#told], "wsmode,", "floated by something else: told a moment later")
moment()
same(told[#told], "wsmode,1", "untagged, not counted: all floating")
dragged.floating = false
handlers["window.update_state"](dragged, { float = false })

dragged.floating = true
handlers["window.update_state"](dragged, { float = true })
wsmode.hold(dragged.address)
moment()
wsmode.release() -- the drag over another way (left behind), still floating
same(told[#told], "wsmode,1", "the drag over another way: counted as it is")
hl.timer = nil

case("an empty floating workspace gone")
windows = {}
wsmode.toggle(5)
same(told[#told], "wsmode,5", "empty, switched: floating")
handlers["workspace.removed"]({ id = 5 })
same(told[#told], "wsmode,", "left and removed: forgotten")

case("the cursor kept still")
done.warps = nil
local ok = pcall(require("lib.cursor").still, function()
	error("boom")
end)
same(ok, false, "the error passed on")
same(done.warps, false, "warps back on all the same")

case("options set for a while")
local set, values = {}, { ["master.mfact"] = 0.5 }
local plain_config, plain_get = hl.config, hl.get_config
hl.config = function(c)
	set[#set + 1] = c
	for k, v in pairs(c.master or {}) do
		values["master." .. k] = v
	end
end
hl.get_config = function(key)
	return values[key]
end
ok = pcall(require("lib.options").with, { master = { mfact = 0.7 } }, function()
	same(values["master.mfact"], 0.7, "set while it runs")
	error("boom")
end)
same(ok, false, "the error passed on")
same(values["master.mfact"], 0.5, "set back all the same")
hl.config, hl.get_config = plain_config, plain_get

case("SUPER + SHIFT + F")
local lone = tiledwin("0x31", 9, 69, 1902, 929)
lone.fullscreen, lone.monitor = 0, monitor(0, 1)
windows = { lone }
require("actions.floating").toggle(lone)
same(lone.floating, true, "floats")
same(
	("%d %d %d %d"):format(done.at.x, done.at.y, done.size.x, done.size.y),
	"320 160 1280 720",
	"two thirds of the screen each way, centred between the bar and the dock"
)
same(told[#told], "wsmode,1", "one you floated: the workspace floating")
require("actions.floating").toggle(lone)
same(lone.floating, false, "toggled again: tiled")

case("floating back where it was")
local function box(w)
	return ("%d %d %d %d"):format(w.at.x, w.at.y, w.size.x, w.size.y)
end
-- as Hyprland tiles a window: into the layout's place
local function tiles(w, x)
	w.floating, w.at, w.size = false, { x = x, y = 69 }, { x = 946, y = 929 }
	handlers["window.update_state"](w, { float = false })
end
local placed = tiledwin("0x41", 100, 100, 800, 600)
placed.floating, placed.tags, placed.fullscreen, placed.monitor = true, { "floated" }, 0, monitor(0, 1)
local other2 = tiledwin("0x42", 965, 69, 946, 929)
windows = { placed, other2 }
wsmode.toggle(1) -- mixed: floats the tiled one too
same(box(other2), "320 160 1280 720", "never floated: centred, at the floating size")
wsmode.toggle(1) -- all floating: tiles them, each remembered where it was
tiles(placed, 9)
tiles(other2, 965)
wsmode.toggle(1)
same(box(placed), "100 100 800 600", "the switch floats it back where it was, at its size")
same(box(other2), "320 160 1280 720", "and the other where it was too")

-- SUPER + SHIFT + F: tiled, then floated again, back where it was
placed.at = { x = 200, y = 150 }
require("actions.floating").toggle(placed)
tiles(placed, 9)
require("actions.floating").toggle(placed)
same(box(placed), "200 150 800 600", "SUPER + SHIFT + F floats it back where it was")

-- partly past the screen's edge: moved in, all on it, at its size
require("actions.floating").toggle(placed)
tiles(placed, 9)
wsmode.remember(placed, { at = { x = 1500, y = 100 }, size = { x = 800, y = 600 } })
require("actions.floating").toggle(placed)
same(box(placed), "1119 100 800 600", "partly past the screen's edge: moved in, its border too, at its size")

-- its title bar under the bar: moved down so it shows (the room from y 32, the title bar 26 px, the border 1)
require("actions.floating").toggle(placed)
tiles(placed, 9)
wsmode.remember(placed, { at = { x = 200, y = 40 }, size = { x = 800, y = 600 } })
require("actions.floating").toggle(placed)
same(box(placed), "200 59 800 600", "its title bar under the bar: moved down, all of it in sight")

-- bigger than the screen: the floating size, centred
require("actions.floating").toggle(placed)
tiles(placed, 9)
wsmode.remember(placed, { at = { x = 0, y = 0 }, size = { x = 2000, y = 600 } })
require("actions.floating").toggle(placed)
same(box(placed), "320 160 1280 720", "bigger than the screen: centred, at the floating size")

-- on the other screen: the same place from that screen's corner
wsmode.remember(placed, { at = { x = 2020, y = 120 }, size = { x = 800, y = 600 } })
local there = wsmode.recall(placed, all[1])
same(box(there), "100 120 800 600", "floated on the right screen, shown on the left one: the same place on it")

-- fullscreen or maximized: not where it floats, the place before kept
placed.fullscreen, placed.at, placed.size = 1, { x = 0, y = 32 }, { x = 1920, y = 975 }
wsmode.remember(placed)
placed.fullscreen = 0
same(box(wsmode.recall(placed, all[1])), "100 120 800 600", "maximized as it tiled: the place before kept")

-- a tiled window pulled out by its title bar: the size it last floated at, not the floating size
done = {}
local pulled = tiledwin("0x44", 965, 69, 946, 929)
pulled.monitor = monitor(0, 1)
wsmode.remember(pulled, { at = { x = 200, y = 200 }, size = { x = 700, y = 450 } })
pulled.floating = true -- as Hyprland floats it for the drag
snap.move(pulled, { x = 1000, y = 80 }, { tiled = true, super = false })
same(box(pulled), "965 69 700 450", "pulled out: its last floating size, from where it was")
snap.cancel()

-- let go on an edge: remembered where it was before the drag
placed.at, placed.size = { x = 300, y = 200 }, { x = 700, y = 500 }
local edge = {
	tiled = false,
	super = false,
	at = { x = 300, y = 200 },
	size = { x = 700, y = 500 },
	box = { at = { x = 5, y = 500 }, size = { x = 700, y = 500 } },
}
local anchor = tiledwin("0x4f", 965, 69, 946, 929) -- a tiled window: the workspace tiled, the edge tiles
windows = { placed, other2, anchor }
snap.drop(placed, { x = 5, y = 500 }, edge)
windows = { placed, other2 }
tiles(placed, 9)
require("actions.floating").toggle(placed)
same(box(placed), "300 200 700 500", "snapped in from an edge, floated again: where it was before the drag")

-- closed: forgotten (a new window may get its address)
require("actions.floating").toggle(placed)
tiles(placed, 9)
handlers["window.close"](placed)
require("actions.floating").toggle(placed)
same(box(placed), "320 160 1280 720", "closed and opened again: centred")

-- a new window on this floating workspace: 32 px past the furthest down
local newest = tiledwin("0x43", 0, 0, 100, 100)
newest.monitor = monitor(0, 1)
windows[#windows + 1] = newest
handlers["window.open"](newest)
same(box(newest), "352 192 1280 720", "a new window: past the last one, at the floating size")

-- an app's window closed while floating: its next window floats there, a second one not on top of it
local term = tiledwin("0x45", 400, 300, 900, 500)
term.class, term.floating, term.tags, term.monitor = "kitty", true, { "floated" }, monitor(0, 1)
windows[#windows + 1] = term
handlers["window.close"](term)
table.remove(windows)
local term2 = tiledwin("0x46", 0, 0, 100, 100)
term2.class, term2.monitor = "kitty", monitor(0, 1)
windows[#windows + 1] = term2
handlers["window.open"](term2)
same(box(term2), "400 300 900 500", "its app's next window: where the last one floated, at its size")
local term3 = tiledwin("0x47", 0, 0, 100, 100)
term3.class, term3.monitor = "kitty", monitor(0, 1)
windows[#windows + 1] = term3
handlers["window.open"](term3)
same(box(term3) ~= "400 300 900 500", true, "a second one: not on top of the first, the cascade")

-- let go on an edge of a floating workspace: floating in a half, or the whole room, its frame in (the room from y 32
-- to 1007, gaps_out 8, gaps_in 4, border 1, title bar 26)
local function edge_drag(at)
	return {
		tiled = false,
		super = false,
		at = at,
		size = { x = 700, y = 500 },
		box = { at = at, size = { x = 700, y = 500 } },
	}
end
term3.tags = { "floated" }
term3.floating = true
local d = edge_drag({ x = 300, y = 200 })
snap.move(term3, { x = 5, y = 500 }, d)
same(told[#told], "snap,8,40,948,959", "the left edge of a floating workspace: its left half shown")
snap.drop(term3, { x = 5, y = 500 }, d)
same(box(term3), "9 67 946 931", "let go there: floating in the left half")
same(term3.floating, true, "still floating")
same(wsmode.floats(1), true, "the workspace still floating")
snap.drop(term3, { x = 1915, y = 900 }, edge_drag({ x = 9, y = 67 }))
same(box(term3), "965 67 946 931", "the right edge, its lower half: the right half")
snap.drop(term3, { x = 960, y = 10 }, edge_drag({ x = 965, y = 67 }))
same(box(term3), "9 67 1902 931", "the top: the whole room")

case("tiled again at its sizes")
-- workspace 6: a main window made wider (⅔), a stack of two, the top one made taller
local function tile(addr, x, y, w, h)
	local t = tiledwin(addr, x, y, w, h)
	t.workspace, t.monitor = { id = 6 }, monitor(0, 1)
	return t
end
local wide = tile("0x61", 9, 69, 1262, 929)
wide.layout = { perc_master = 2 / 3 }
local upper = tile("0x62", 1281, 69, 630, 600)
local lower = tile("0x63", 1281, 673, 630, 325)
windows = { wide, upper, lower }
wsmode.toggle(6) -- floats them whole
same(counting(windows, true), 3, "floated whole")
-- moved about while floating: the cascade order isn't master's any more
wide.at, upper.at, lower.at = { x = 700, y = 400 }, { x = 100, y = 100 }, { x = 300, y = 200 }
-- as master tiles them, one after the other, with its rule: a window joining two tiled ones or more is made the main
-- window, unless the focused window is one of the stack. The main window on the left, the stack down the right
local nodes, order, resized, focuses = {}, {}, {}, {}
local split = nil
focused = lower -- the last one used, floating as the switch begins
local function lay()
	local row = 0
	for _, nd in ipairs(nodes) do
		local w = nd.window
		if nd.main then
			w.at, w.size = { x = 9, y = 69 }, { x = 946, y = 929 }
		else
			w.at, w.size = { x = 965, y = 69 + row * 465 }, { x = 946, y = 460 }
			row = row + 1
		end
	end
end
local plain = hl.dispatch
hl.dispatch = function(action)
	plain(action)
	if type(action) ~= "table" then
		return
	end
	if action.what == "focus" then
		focused = action.window
		focuses[#focuses + 1] = action.window.address
	elseif action.what == "float" and not action.on then
		order[#order + 1] = action.window.address
		local opening = nil
		for _, nd in ipairs(nodes) do
			if nd.window == focused then
				opening = nd
			end
		end
		if opening == nil then -- the focused window isn't tiled: the main window
			for _, nd in ipairs(nodes) do
				opening = nd.main and nd or opening
			end
		end
		local node = { window = action.window, main = #nodes == 0 }
		if node.main then
			split = mfact -- what master gives a main window made with none there
		end
		if #nodes + 1 > 2 and opening ~= nil and opening.main then
			for _, nd in ipairs(nodes) do
				nd.main = false
			end
			node.main = true
		end
		nodes[#nodes + 1] = node
		lay()
	elseif action.what == "size" then
		resized[#resized + 1] = ("%s %d %d"):format(action.window.address, action.x, action.y)
	end
end
hl.timer = function(f)
	queued[#queued + 1] = f
end
wsmode.toggle(6) -- tiles them whole
same(#resized, 0, "no window resized while they settle: master's resize would cut their animation short")
moment()
hl.timer = nil
hl.dispatch = plain
same(table.concat(order, " "), "0x61 0x62 0x63", "tiled in master's order as it floated, not the cascade's")
local _, back = wsmode.windows(6)
same(
	("%s %s %s"):format(back[1].address, back[2].address, back[3].address),
	"0x61 0x62 0x63",
	"the main window the main one again, the stack as it was"
)
same(focused, lower, "the focus given back")
same(("%.4f"):format(split), "0.6667", "the split back: master.mfact the kept one as the main window was made")
same(mfact, 0.5, "and master.mfact as it was after")
same(
	table.concat(resized, ", "),
	"0x62 946 600",
	"the stack's top one's height back, the main window's width not resized"
)

-- a window more since: the order kept, the sizes not
windows = { wide, upper, lower }
for _, w in ipairs(windows) do
	w.floating, w.tags = false, {}
end
wsmode.toggle(6)
local extra = tile("0x64", 500, 500, 800, 600)
extra.floating, extra.tags = true, { "floated" }
windows[#windows + 1] = extra
order, resized, n = {}, {}, 0
hl.dispatch = function(action)
	plain(action)
	if type(action) == "table" and action.what == "float" and not action.on then
		n = n + 1
		order[#order + 1] = action.window.address
	elseif type(action) == "table" and action.what == "size" then
		resized[#resized + 1] = action.window.address
	end
end
wsmode.toggle(6)
hl.dispatch = plain
same(table.concat(order, " "), "0x61 0x62 0x63 0x64", "the kept ones in their order, the new one after")
same(#resized, 0, "a window more: the sizes left to master")

case("a window of the stack dragged by its title bar")
-- last: windrag.lua's handlers take the place of wsmode.lua's in this stand-in
local tick
hl.timer = function(f)
	tick = f
	return { set_enabled = function() end }
end
local pointer = { x = 1500, y = 540 }
hl.get_cursor_pos = function()
	return { x = pointer.x, y = pointer.y }
end
local lead = tiledwin("0x50", 9, 69, 946, 929)
local stack = tiledwin("0x51", 965, 520, 946, 479)
stack.mapped, stack.monitor = true, monitor(0, 1)
windows = { lead, stack }
require("actions.windrag")
-- Hyprland lifts it out of the layout, then focuses it
stack.floating = true
handlers["window.update_state"](stack, { float = true })
handlers["window.active"](stack, 128)
-- it grows a little, as Hyprland sizes it again, and follows the cursor
stack.size = { x = 946, y = 495 }
pointer, stack.at = { x = 1520, y = 540 }, { x = 985, y = 520 }
tick()
local function told_since(n, text)
	for i = n + 1, #told do
		if told[i] == text then
			return true
		end
	end
	return false
end
local mark = #told
pointer, stack.at = { x = 5, y = 540 }, { x = stack.at.x - 1515, y = 520 }
tick()
same(told_since(mark, "windrag,move,5,540"), true, "grown as it was lifted: still a drag")
same(told[#told], "snap,8,40,948,959", "on the left edge: the main window's place shown")
-- let go: Hyprland tiles it back at the bottom of the stack, then focuses it
laid = {}
stack.floating, stack.at, stack.size = false, { x = 965, y = 69 }, { x = 946, y = 929 }
handlers["window.active"](stack, 128)
same(table.concat(laid, " "), "swapwithmaster", "let go there: made the main window")
same(told[#told], "windrag,end,5,540", "the drop told")

-- the order Lua hears it in: the drag's focus first, the window floated just after
stack.at, stack.size = { x = 965, y = 520 }, { x = 946, y = 479 }
pointer = { x = 1500, y = 540 }
handlers["window.active"](stack, 128)
stack.floating = true
handlers["window.update_state"](stack, { float = true })
stack.size = { x = 946, y = 495 }
pointer, stack.at = { x = 1520, y = 540 }, { x = 985, y = 520 }
tick()
mark = #told
pointer, stack.at = { x = 5, y = 540 }, { x = stack.at.x - 1515, y = 520 }
tick()
same(told_since(mark, "windrag,move,5,540"), true, "floated after its focus, grown: still a drag")
laid = {}
stack.floating, stack.at, stack.size = false, { x = 965, y = 69 }, { x = 946, y = 929 }
handlers["window.active"](stack, 128)
same(table.concat(laid, " "), "swapwithmaster", "and made the main window, let go on the left edge")

-- a float no focus followed isn't taken for a later drag's lift: a floating window dragged keeps its size
local loose = tiledwin("0x52", 600, 300, 800, 600)
loose.floating, loose.mapped, loose.monitor = true, true, monitor(0, 1)
windows = { lead, stack, loose }
handlers["window.update_state"](loose, { float = true }) -- floated some other way, no drag
handlers["window.active"](lead, 128) -- another focus in between
done = {}
pointer = { x = 900, y = 310 }
handlers["window.active"](loose, 128) -- now dragged by its title bar, floating already
pointer, loose.at = { x = 920, y = 310 }, { x = 620, y = 300 }
tick()
same(done.size, nil, "a floating window dragged: not resized as one lifted out of the layout")

-- a focus no drag follows: watched a while, then not any more
handlers["window.active"](loose, 128) -- the drag above let go
loose.at = { x = 600, y = 300 }
pointer = { x = 900, y = 310 }
handlers["window.active"](loose, 128)
for _ = 1, 130 do -- past 2 s, the cursor still
	tick()
end
mark = #told
pointer, loose.at = { x = 920, y = 310 }, { x = 620, y = 300 }
tick()
same(told_since(mark, "windrag,move,920,310"), false, "a window moving long after its focus: not taken for a drag")

if failed > 0 then
	print(("  %d of %d checks failed"):format(failed, count))
	os.exit(1)
end
