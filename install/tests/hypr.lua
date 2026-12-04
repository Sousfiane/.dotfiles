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

local monitors, rules, timers, events, commands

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
	rules, timers, events, commands = {}, {}, {}, {}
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
		on = function() end,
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
d.apply()
same(rule(ASUS):match("%a+$") .. rule(IIYAMA):match("%a+$"), "onon", "unplugged: the others come back")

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

---------- dragging, snapping, floating workspaces ----------

case("snapping")
-- a 1920 x 1080 screen right of another, a 32 px bar on top and a 73 px dock below
forget()
local done, told = {}, {}
local windows = {}
local handlers = {}
hl = {
	on = function(name, f)
		handlers[name] = f
	end,
	get_monitors = function()
		return {
			{
				x = 1920,
				y = 0,
				width = 1920,
				height = 1080,
				scale = 1,
				transform = 0,
				reserved = { top = 32, right = 0, bottom = 73, left = 0 },
			},
		}
	end,
	get_windows = function()
		return windows
	end,
	get_workspace = function(id)
		return { id = tonumber(id) }
	end,
	get_config = function(key)
		local values = {
			["general.gaps_in"] = { top = 4, right = 4, bottom = 4, left = 4 },
			["general.gaps_out"] = { top = 8, right = 8, bottom = 8, left = 8 },
			["general.border_size"] = 1,
			["plugin.hyprbars.bar_height"] = 28,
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
			end
		else
			told[#told + 1] = action
		end
	end,
	dsp = {
		event = function(e)
			return e
		end,
		window = {
			resize = function(r)
				return { what = "size", x = r.x, y = r.y }
			end,
			move = function(m)
				return { what = "at", x = m.x, y = m.y }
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
local snap = require("actions.snap")
local wsmode = require("actions.wsmode")
local function box()
	return ("%d %d %d %d"):format(done.at.x, done.at.y, done.size.x, done.size.y)
end
local room = { x = 1920, y = 32, w = 1920, h = 975 }
same(snap.zone(room, { x = 1925, y = 500 }), "left", "the left edge")
same(snap.zone(room, { x = 1925, y = 100 }), "topleft", "its top quarter")
same(snap.zone(room, { x = 3835, y = 1000 }), "bottomright", "the right edge's bottom quarter")
same(snap.zone(room, { x = 2500, y = 500 }), nil, "away from the edges")
same(snap.zone(room, { x = 1925, y = 10 }), nil, "on the bar: it's the bar's")
same(snap.zone(room, { x = 1925, y = 1050 }), nil, "on the dock")

local win = { address = "0x1", floating = true, pinned = false, tags = {}, workspace = { id = 1 } }
local drag = { tiled = false, super = false, box = { at = { x = 2400, y = 300 }, size = { x = 960, y = 540 } } }
windows = { win }
snap.drop(win, { x = 1921, y = 500 }, drag)
same(box(), "1929 69 946 929", "a floating window to the left edge: the left half, inside gaps, border and title bar")
done = {}
snap.drop(win, { x = 3839, y = 40 }, drag)
same(box(), "2885 69 946 446", "the right edge's top: its top quarter")
done = {}
snap.drop(win, { x = 2500, y = 500 }, drag)
same(done.at, nil, "away from the edges: left where it is")

-- dragged again, still at its snapped size (the top right quarter, the last one), grabbed 900 px along its bar
win.at, win.size, done = { x = 2885, y = 69 }, { x = 946, y = 446 }, {}
snap.move(win, { x = 3785, y = 55 }, drag)
same(box(), "2885 69 960 540", "a snapped window dragged away: its size before, from its top left corner")
snap.move(win, { x = 1921, y = 500 }, drag)
same(told[#told], "snap,1928,40,948,959", "the box, told to Quickshell during the drag")
snap.cancel()
same(told[#told], "snap,none", "and taken away")

-- a tiled window dragged by its title bar: Hyprland tiled it back as the drag ended
win = { address = "0x2", floating = false, pinned = false, tags = {}, workspace = { id = 1 } }
windows = { win }
drag = { tiled = true, super = false, box = { at = { x = 2400, y = 300 }, size = { x = 960, y = 540 } } }
done = {}
snap.drop(win, { x = 2500, y = 500 }, drag)
same(win.floating, true, "a tiled window dragged by its title bar floats")
same(box(), "2400 300 960 540", "where it was let go")
same(wsmode.mode(1), "float", "its workspace is floating")
same(told[#told], "wsmode,1=float", "told to the bar")

win.floating, win.tags, done = false, {}, {}
drag.super = true
snap.drop(win, { x = 2500, y = 500 }, drag)
same(win.floating, false, "with SUPER held, it stays tiled")
same(wsmode.mode(1), "tile", "and its workspace with it")

drag.super = false
snap.drop(win, { x = 2500, y = 10 }, drag)
same(win.floating, false, "let go on the bar (to a workspace): tiled still")

snap.drop(win, { x = 3839, y = 500 }, drag)
same(win.floating and box(), "2885 69 946 929", "pulled out to the right edge: floating, the right half")

wsmode.tile_all(1)
same(win.floating, false, "tile_all tiles it again")
handlers["window.update_state"](win, { float = false })
same(#win.tags, 0, "no longer one you floated")
same(told[#told], "wsmode,", "the bar told: no floating workspace")

win.floating, win.pinned, win.tags = true, true, { "floated" }
same(wsmode.mode(1), "tile", "the pinned popout doesn't count")

if failed > 0 then
	print(("  %d of %d checks failed"):format(failed, count))
	os.exit(1)
end
