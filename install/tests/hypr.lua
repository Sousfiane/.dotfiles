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

local ASUS = "desc:ASUSTek COMPUTER INC VG259QR M5LMQS094202"
local IIYAMA = "desc:iiyama Corporation PL2488H 0"
local TV = "desc:Technical Concepts Ltd Beyond TV 0x00010000"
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
		screen("DP-1", ASUS, true, { { 1920, 1080, 165.004 }, { 1280, 720, 60 } }),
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
				if rule.output == "desc:" .. m.description then
					m.enabled = not rule.disabled
				end
			end
		end,
		workspace_rule = function() end,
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

local function fresh()
	os.remove(STATE .. "displays")
	os.remove(STATE .. "tv")
	os.remove(STATE .. "main")
	plug()
	return load()
end

local ASUS_DEFAULT, IIYAMA_DEFAULT = "1920x1080@165 1920x0 s1 t0 v0 on", "1920x1080@60 3840x0 s1 t0 v0 on"

case("screens, as monitors.lua has them")
local d = fresh()
same(rule(ASUS), ASUS_DEFAULT, "the ASUS")
same(rule(IIYAMA), IIYAMA_DEFAULT, "the iiyama")
same(rule(TV), "preferred 0x0 s2 t0 v0 off", "the TV")
same(hl.configured.cursor.default_monitor, ASUS, "the main one")

case("a change without an answer")
d.set(ASUS, { mode = "1280x720@60.00" })
same(rule(ASUS), "1280x720@60.00 1920x0 s1 t0 v0 on", "tried")
same(rule(IIYAMA), "1920x1080@60 3200x0 s1 t0 v0 on", "its neighbour follows")
same(#events, 0, "not counted before it's made")
pass(200)
same(events[1], "displays,trial,15", "told")
pass(15000)
same(rule(ASUS), ASUS_DEFAULT, "back")
same(rule(IIYAMA), IIYAMA_DEFAULT, "its neighbour too")
same(read(STATE .. "displays"), "", "nothing kept")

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
same(rule(ASUS), ASUS_DEFAULT, "tried")
d.revert()
same(rule(ASUS), "1280x720@60.00 1920x0 s1 t0 v2 on", "given up")
d.reset(ASUS)
d.keep()
same(read(STATE .. "displays"), "", "kept: nothing left in the file")

case("the default, picked by hand")
d.set(ASUS, { mode = "1920x1080@165.00", scale = 1, transform = 0, vrr = 0 })
d.keep()
same(read(STATE .. "displays"), "", "isn't a change")

case("a mode the screen doesn't list")
d.set(ASUS, { mode = "1920x1080@240.00" })
same(rule(ASUS), ASUS_DEFAULT, "isn't forced")
d.revert()

case("a reload during a trial")
d.set(ASUS, { scale = 2 })
d = load()
same(rule(ASUS), ASUS_DEFAULT, "ends it")

case("another screen off")
d = fresh()
d.power(IIYAMA, false, true)
same(rule(IIYAMA):match("%a+$"), "off", "at once")
same(read(STATE .. "displays"), IIYAMA .. "\tdisabled=true\n", "kept")
d.power(ASUS, false, true)
same(rule(ASUS), ASUS_DEFAULT, "never the last one")
d.power(IIYAMA, true, true)
same(rule(IIYAMA), IIYAMA_DEFAULT, "on again")
same(read(STATE .. "displays"), "", "nothing left in the file")

case("the panel's own screen off")
d.power(ASUS, false, false)
same(rule(ASUS):match("%a+$"), "off", "on trial")
pass(200)
pass(15000)
same(rule(ASUS), ASUS_DEFAULT, "back")

case("only the TV on, then off")
d = fresh()
d.power(TV, true, true)
same(read(STATE .. "tv"), "on\n", "the TV's own file")
d.power(ASUS, false, true)
d.power(IIYAMA, false, true)
same(rule(ASUS):match("%a+$") .. rule(IIYAMA):match("%a+$"), "offoff", "the others off")
require("actions.tv").toggle()
same(rule(ASUS):match("%a+$") .. rule(IIYAMA):match("%a+$"), "onon", "they come back: a screen is left to see")

case("an off screen between two")
d = fresh()
d.power(TV, true, true)
d.power(ASUS, false, true)
same(rule(IIYAMA), "1920x1080@60 1920x0 s1 t0 v0 on", "leaves no gap")

case("a screen not in monitors.lua")
monitors[#monitors + 1] = screen("DP-9", "desc:Acme 1", true, { { 1920, 1080, 60 } })
d.set("desc:Acme 1", { scale = 1.5 })
d.keep()
d = load()
same(rule("desc:Acme 1"), "preferred auto s1.5 t0 v0 on", "kept, placed by Hyprland")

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
d.main(ASUS)
same(read(STATE .. "main"), "", "the default isn't kept")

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

if failed > 0 then
	print(("  %d of %d checks failed"):format(failed, count))
	os.exit(1)
end
