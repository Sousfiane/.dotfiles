local theme = require("lib.theme")
local floating = require("actions.floating")
local popout = require("actions.popout")

hl.window_rule({
	-- apps asking to be maximized
	name = "suppress-maximize-events",
	match = { class = ".*" },

	suppress_event = "maximize",
})

hl.window_rule({
	-- Fix some dragging issues with XWayland
	name = "fix-xwayland-drags",
	match = {
		class = "^$",
		title = "^$",
		xwayland = true,
		float = true,
		fullscreen = false,
		pin = false,
	},

	no_focus = true,
})

hl.window_rule({
	name = "floating-windows",
	match = {
		class = "^(org.localsend.localsend_app|FloatingTerm|nm-connection-editor|org.gnome.NautilusPreviewer|hyprland-share-picker)$",
	},
	float = true,
	center = true,
	size = { "monitor_w*" .. floating.fraction, "monitor_h*" .. floating.fraction }, -- the same as SUPER + SHIFT + F
})

-- Each workspace has its theme: an app's windows open on its workspace, shown as they do. 1 terminal, 2 browser,
-- 3 chat, 4 games, 5 media, 6 creation. Anything else opens where you are, next to the focused window in the strip.
-- Only where a window opens: it can be moved anywhere after. They're on no screen in particular.

-- the floating terminal (FloatingTerm) is another class: it stays where you are
hl.window_rule({
	name = "terminal-on-ws1",
	match = { class = "^(kitty)$" },
	workspace = "1",
})

-- not its picture-in-picture, which is for watching from elsewhere
hl.window_rule({
	name = "browser-on-ws2",
	match = { class = "^(zen)$", title = "negative:^(Picture-in-Picture)$" },
	workspace = "2",
})

-- the browser's picture-in-picture: as SUPER + P makes a window (actions/popout.lua), from the moment it opens
hl.window_rule({
	name = "browser-pip",
	match = { class = "^(zen)$", title = "^(Picture-in-Picture)$" },
	float = true,
	pin = true,
	center = true,
	size = { "monitor_w*" .. popout.fraction, "monitor_h*" .. popout.fraction },
	keep_aspect_ratio = true,
})

hl.window_rule({
	name = "chat-on-ws3",
	match = { class = "^(vesktop)$" },
	workspace = "3",
})

-- Games on 4: the launchers and the games. Steam, its web helper and every Proton game (steam_app_*,
-- also what Heroic's umu runs give, steam_app_default); Heroic; gamescope; Prism Launcher and Minecraft (its
-- class has the version: "Minecraft* 1.21.11"). Games that pick their own
-- class (native ones, a game run in plain Wine: its .exe) are listed by name, so other Wine programs
-- stay where they open
hl.window_rule({
	name = "games-on-ws4",
	match = { class = "(?i)^(steam.*|heroic|gamescope|cs2|(org\\.prismlauncher\\.)?prismlauncher|minecraft.*)$" },
	workspace = "4",
})

-- The games themselves (not their launchers) show each frame as soon as it's drawn, tearing rather than waiting for
-- the screen's refresh: less input lag. Only while the game is fullscreen; `hyprctl monitors` says
-- "activelyTearing" then.
hl.config({ general = { allow_tearing = true } })

hl.window_rule({
	name = "games-tearing",
	match = { class = "(?i)^(steam_app_.*|gamescope|cs2|minecraft.*)$" },
	immediate = true,
})

hl.window_rule({
	name = "media-on-ws5",
	match = { class = "(?i)^(spotify|vlc)$" },
	workspace = "5",
})

-- OBS, GIMP, REAPER, Vegas (Wine's class is its .exe). OBS's class is "obs", as its desktop file says: the same
-- here, below and in its global shortcuts (config/binds/apps.lua)
hl.window_rule({
	name = "creation-on-ws6",
	match = { class = "(?i)^(obs|gimp.*|reaper|vegas130\\.exe)$" },
	workspace = "6",
})

-- OBS gets background rendering
hl.window_rule({
	name = "obs-render-unfocused",
	match = { class = "^(obs)$" },
	render_unfocused = true,
})

hl.layer_rule({
	name = "quickshell-rules",
	match = {
		namespace = "^qs-.*$",
	},
	no_anim = true,
	blur = true,
	ignore_alpha = 0.6,
	xray = true,
})

-- the screenshot panel's region selection (hyprshot runs slurp, whose layer is "selection"): there at once
hl.layer_rule({
	name = "noanim-layers",
	match = { namespace = "^(selection)$" },
	no_anim = true,
})

-- the rules set per app from Quickshell (the dock's menu, the hub's Window Rules page): after the ones above, so they win
require("actions.rules").apply()

-- hyprbars' own field is an error without it: the plugins come after the first load, which they have done again
if hl.plugin.hyprbars ~= nil then
	hl.window_rule({
		-- hyprbars has no inactive title color: titles are subtle (plugins.lua), the focused one gets Theme.text
		name = "titlebar-focused-text",
		match = { focus = true },
		["hyprbars:title_color"] = theme.rgb("text"),
	})
end
