-- a function of the shell (menus, volume, media, OSD): a custom event that Quickshell runs (services/util/Binds.qml).
-- The same as `qs ipc call <target> <function>`, which would start a Quickshell at each press
local function shell(...)
	return hl.dsp.event("qs," .. table.concat({ ... }, ","))
end

--------------------------------------------------
-- 🪟 Window management
--------------------------------------------------

hl.bind("SUPER + Q", hl.dsp.window.close(), { description = "Close active window" })

hl.bind("SUPER + F", hl.dsp.window.fullscreen(), { description = "Toggle fullscreen" })

hl.bind("SUPER + SHIFT + F", require("actions.floating").toggle, { description = "Toggle floating and resize window" })

hl.bind("SUPER + P", require("actions.popout").toggle, { description = "Toggle picture-in-picture / popup mode" })

hl.bind("SUPER + A", shell("overview", "toggle"), { description = "Overview: every strip" })

hl.bind("SUPER + T", require("actions.tv").toggle, { description = "Toggle the TV (left of the main screen)" })

--------------------------------------------------
-- 🚀 Menus
--------------------------------------------------

-- each opens or closes a Quickshell panel
local menus = {
	{ key = "Space", target = "launcher", description = "Menu: Apps" },
	{ key = "W", target = "wallpaper", description = "Menu: Wallpapers" },
	{ key = "V", target = "clipboard", description = "Menu: Clipboard" },
	{ key = "M", target = "mixer", description = "Menu: Mixer" },
	{ key = "U", target = "updates", description = "Menu: Updates" },
	{ key = "N", target = "notifs", description = "Menu: Notifications" },
	{ key = "D", target = "dotfiles", description = "Menu: Dotfiles" },
	{ key = "S", target = "screenshot", description = "Menu: Screenshot" },
	{ key = "O", target = "displays", description = "Menu: Displays" },
	{ key = "Escape", target = "power", description = "Menu: Power" },
	-- SUPER + / : on the French layout / is SHIFT + :, and a key is matched by what it types without SHIFT
	{ key = "SHIFT + colon", target = "keybinds", description = "Menu: Keybinds" },
	-- where / is a key of its own (QWERTY)
	{ key = "slash", target = "keybinds", description = "Menu: Keybinds" },
	{ key = "ALT + Space", target = "hub", description = "Menu: Hub" },
}

for _, m in ipairs(menus) do
	hl.bind("SUPER + " .. m.key, shell(m.target, "toggle"), { description = m.description })
end

-- as macOS's Cmd + , : on the page they were left on
hl.bind("SUPER + comma", shell("hub", "page", ""), { description = "Menu: Settings" })

--------------------------------------------------
-- 🔌 Session
--------------------------------------------------

hl.bind("SUPER + Backspace", shell("lock", "lock"), { description = "Lock screen" })

hl.bind("SUPER + SHIFT + Backspace", hl.dsp.exec_cmd("uwsm stop"), { description = "Stop session / Logout" })

--------------------------------------------------
-- 🪄 App switcher
--------------------------------------------------

-- the app switcher (macOS's Cmd + Tab, with ALT: SUPER + Tab is the workspaces). ALT + ² (the key above Tab,
-- by keycode) goes through the windows of the app in front, as Cmd + ` does. Letting go of ALT goes to the
-- chosen one: passed on to the apps too (non_consuming), a no-op when the switcher isn't open, and not
-- dropped for the Tab pressed in between (transparent)
hl.bind("ALT + Tab", shell("switcher", "next", "apps"), { description = "App switcher: next app" })
hl.bind("ALT + SHIFT + Tab", shell("switcher", "prev", "apps"), { description = "App switcher: previous app" })
hl.bind("ALT + code:49", shell("switcher", "next", "windows"), { description = "App switcher: next window of the app" })
hl.bind(
	"ALT + SHIFT + code:49",
	shell("switcher", "prev", "windows"),
	{ description = "App switcher: previous window of the app" }
)
hl.bind(
	"ALT + Alt_L",
	shell("switcher", "commit"),
	{ release = true, non_consuming = true, transparent = true, description = "App switcher: go (ALT let go)" }
)

--------------------------------------------------
-- 🖥️ Applications
--------------------------------------------------

-- the terminal always opens a new one, here; the others go to the default app when it's open (actions/apps.lua)
local apps = require("actions.apps")

hl.bind("SUPER + Return", hl.dsp.exec_cmd("uwsm-app -- xdg-terminal-exec"), { description = "Open terminal" })

hl.bind(
	"SUPER + SHIFT + Return",
	hl.dsp.exec_cmd("uwsm-app -- xdg-terminal-exec --app-id=FloatingTerm"),
	{ description = "Open floating terminal" }
)

-- ² (the key above Tab, by keycode)
hl.bind("SUPER + code:49", require("actions.dropterm").toggle, { description = "Drop-down terminal" })

hl.bind(
	"SUPER + E",
	apps.focus_or_open("inode/directory", "org.gnome.Nautilus.desktop"),
	{ description = "Go to or open the file manager" }
)

hl.bind(
	"SUPER + B",
	apps.focus_or_open("x-scheme-handler/https", "zen.desktop"),
	{ description = "Go to or open the browser" }
)

hl.bind(
	"SUPER + C",
	apps.focus_or_open("x-scheme-handler/discord", "vesktop.desktop"),
	{ description = "Go to or open chat" }
)

--------------------------------------------------
-- 🔧 Utilities
--------------------------------------------------

-- Quickshell is a user service (install/units/quickshell.service): restarted through it, so it stays one that
-- always comes back (a `qs` killed and started by hand would run outside it)
hl.bind(
	"SUPER + SHIFT + R",
	hl.dsp.exec_cmd("systemctl --user restart quickshell"),
	{ description = "Restart Quickshell" }
)

--------------------------------------------------
-- 🧭 Focus (vim-style)
--------------------------------------------------

hl.bind("SUPER + H", hl.dsp.layout("focus l"), { description = "Focus window left" })
hl.bind("SUPER + J", hl.dsp.layout("focus d"), { description = "Focus window down" })
hl.bind("SUPER + K", hl.dsp.layout("focus u"), { description = "Focus window up" })
hl.bind("SUPER + L", hl.dsp.layout("focus r"), { description = "Focus window right" })

--------------------------------------------------
-- 🔄 Swap windows
--------------------------------------------------

hl.bind("SUPER + SHIFT + H", hl.dsp.layout("swapcol l"), { description = "Swap column left" })
hl.bind("SUPER + SHIFT + L", hl.dsp.layout("swapcol r"), { description = "Swap column right" })

--------------------------------------------------
-- 📚 Stacks (several windows in one column)
--------------------------------------------------

local stack = require("actions.stack")

hl.bind("SUPER + SHIFT + J", stack.left, { description = "Stack with the column on the left, or leave it" })
hl.bind("SUPER + SHIFT + K", stack.right, { description = "Stack with the column on the right, or leave it" })
hl.bind("SUPER + CTRL + J", hl.dsp.window.move({ direction = "down" }), { description = "Move window down its stack" })
hl.bind("SUPER + CTRL + K", hl.dsp.window.move({ direction = "up" }), { description = "Move window up its stack" })

--------------------------------------------------
-- 🖱️ The strip (scrolling layout), as on a trackpad
--------------------------------------------------

-- the wheel goes along the strip, column by column (down is right); with SHIFT, workspace by workspace
hl.bind("SUPER + mouse_down", hl.dsp.layout("focus r"), { description = "Focus column right (wheel)" })
hl.bind("SUPER + mouse_up", hl.dsp.layout("focus l"), { description = "Focus column left (wheel)" })
hl.bind("SUPER + SHIFT + mouse_down", hl.dsp.focus({ workspace = "m+1" }), { description = "Next workspace (wheel)" })
hl.bind("SUPER + SHIFT + mouse_up", hl.dsp.focus({ workspace = "m-1" }), { description = "Previous workspace (wheel)" })

-- the column's width, through the layout's widths (⅓, ½, ⅔, full: scrolling:explicit_column_widths), as
-- macOS tiles a window to halves and thirds
-- (CTRL: SUPER + ALT + a letter is OBS's)
hl.bind("SUPER + R", hl.dsp.layout("colresize +conf"), { description = "Column wider (⅓ ½ ⅔ full)" })
hl.bind("SUPER + CTRL + R", hl.dsp.layout("colresize -conf"), { description = "Column narrower" })
hl.bind("SUPER + CTRL + mouse_up", hl.dsp.layout("colresize +conf"), { description = "Column wider (wheel)" })
hl.bind("SUPER + CTRL + mouse_down", hl.dsp.layout("colresize -conf"), { description = "Column narrower (wheel)" })

--------------------------------------------------
-- 🔀 Move workspace between monitors
--------------------------------------------------

hl.bind(
	"SUPER + CTRL + H",
	hl.dsp.workspace.move({ monitor = "l" }),
	{ description = "Move workspace to left monitor" }
)

hl.bind(
	"SUPER + CTRL + L",
	hl.dsp.workspace.move({ monitor = "r" }),
	{ description = "Move workspace to right monitor" }
)

--------------------------------------------------
-- 📑 Workspaces
--------------------------------------------------

-- by keycode (1 is 10, 9 is 18): the number row, whatever it types
for i = 1, 9 do
	local code = 9 + i
	hl.bind("SUPER + code:" .. code, hl.dsp.focus({ workspace = i }), { description = "Switch to workspace " .. i })
	hl.bind(
		"SUPER + SHIFT + code:" .. code,
		hl.dsp.window.move({ workspace = i }),
		{ description = "Move window to workspace " .. i }
	)
end

hl.bind("SUPER + Tab", hl.dsp.focus({ workspace = "m+1" }), { description = "Next workspace" })

hl.bind("SUPER + SHIFT + Tab", hl.dsp.focus({ workspace = "m-1" }), { description = "Previous workspace" })

hl.bind("SUPER + CTRL + Tab", hl.dsp.focus({ workspace = "previous" }), { description = "Toggle previous workspace" })

hl.bind("SUPER + SHIFT + N", hl.dsp.focus({ workspace = "empty" }), { description = "Go to first empty workspace" })

--------------------------------------------------
-- 🖱️ Mouse actions
--------------------------------------------------

hl.bind("SUPER + mouse:272", hl.dsp.window.drag(), { mouse = true, description = "Drag window" })

--------------------------------------------------
-- 🔊 Volume (Quickshell shows the OSD)
--------------------------------------------------

hl.bind("XF86AudioRaiseVolume", shell("audio", "up"), { locked = true, repeating = true, description = "Raise volume" })
hl.bind(
	"XF86AudioLowerVolume",
	shell("audio", "down"),
	{ locked = true, repeating = true, description = "Lower volume" }
)
hl.bind("XF86AudioMute", shell("audio", "mute"), { locked = true, description = "Toggle audio mute" })
hl.bind("XF86AudioMicMute", shell("audio", "micMute"), { locked = true, description = "Toggle microphone mute" })

--------------------------------------------------
-- 🎵 Media keys
--------------------------------------------------

hl.bind("XF86AudioNext", shell("media", "next"), { locked = true, description = "Next media track" })
hl.bind("XF86AudioPrev", shell("media", "previous"), { locked = true, description = "Previous media track" })
hl.bind("XF86AudioPlay", shell("media", "toggle"), { locked = true, description = "Play/Pause media" })
hl.bind("XF86AudioPause", shell("media", "toggle"), { locked = true, description = "Play/Pause media" })

--------------------------------------------------
-- 🔠 Caps Lock OSD
--------------------------------------------------

hl.bind("Caps_Lock", shell("osd", "caps"), { release = true, description = "Caps Lock OSD toggle" })

--------------------------------------------------
-- 🎬 OBS Studio (global shortcuts)
--------------------------------------------------

-- sent to OBS wherever the focus is, as SUPER + ALT + the same key (OBS's own shortcuts)
local obs = {
	{ key = "C", description = "OBS: Cam Scene" },
	{ key = "G", description = "OBS: Game Scene" },
	{ key = "B", description = "OBS: Browser Scene" },
	{ key = "P", description = "OBS: Screen Scene" },
	{ key = "T", description = "OBS: Term Scene" },
	{ key = "E", description = "OBS: Edit Scene" },
	{ key = "R", description = "OBS: Toggle Recording" },
	{ key = "S", description = "OBS: Toggle Streaming" },
	{ key = "M", description = "OBS: Mute Microphone" },
	{ key = "H", description = "OBS: Hide Cam + Mute" },
}

for _, o in ipairs(obs) do
	hl.bind(
		"SUPER + ALT + " .. o.key,
		hl.dsp.send_shortcut({ mods = "SUPER + ALT", key = o.key, window = "class:^(obs)$" }),
		{ description = o.description }
	)
end
