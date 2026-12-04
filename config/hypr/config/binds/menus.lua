-- Quickshell's panels and the app switcher.
local shell = require("lib.shell")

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
	-- the key left of the right SHIFT, by keycode: / on QWERTY, ! on AZERTY
	{ key = "code:61", target = "keybinds", description = "Menu: Keybinds" },
	{ key = "ALT + Space", target = "hub", description = "Menu: Hub" },
}

for _, m in ipairs(menus) do
	hl.bind("SUPER + " .. m.key, shell(m.target, "toggle"), { description = m.description })
end

-- as macOS's Cmd + , : on the page they were left on
hl.bind("SUPER + comma", shell("hub", "page", ""), { description = "Menu: Settings" })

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
