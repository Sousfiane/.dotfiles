-- Opening apps, and OBS's shortcuts sent to it from anywhere.

--------------------------------------------------
-- 🖥️ Applications
--------------------------------------------------

-- the terminal always opens a new one, on its workspace (actions/rules.lua); the floating one where you are, its class
-- floated by rules.lua; the others go to the default app's window, or open it (the shell's DefaultApps.focusOrOpen, by
-- the type of file or link it opens, then the app when none is set)
local shell = require("lib.shell")
local theme = require("lib.theme")

hl.bind("SUPER + Return", hl.dsp.exec_cmd("uwsm-app -- xdg-terminal-exec"), { description = "Open terminal" })

hl.bind(
	"SUPER + SHIFT + Return",
	hl.dsp.exec_cmd("uwsm-app -- xdg-terminal-exec --app-id=" .. theme.classes.floatingTerminal),
	{ description = "Open floating terminal" }
)

hl.bind(
	"SUPER + E",
	shell("apps", "focusOrOpen", "inode/directory", "org.gnome.Nautilus.desktop"),
	{ description = "Go to or open the file manager" }
)

hl.bind(
	"SUPER + B",
	shell("apps", "focusOrOpen", "x-scheme-handler/https", "zen.desktop"),
	{ description = "Go to or open the browser" }
)

hl.bind(
	"SUPER + C",
	shell("apps", "focusOrOpen", "x-scheme-handler/discord", "vesktop.desktop"),
	{ description = "Go to or open chat" }
)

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
