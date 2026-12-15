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
	-- the shell's floating terminal (SUPER + SHIFT + Return) and the screen share picker; apps that always float are
	-- set from the shell (actions/rules.lua)
	match = { class = "^(" .. theme.classes.floatingTerminal .. "|hyprland-share-picker)$" },
	float = true,
	center = true,
	size = { "monitor_w*" .. floating.fraction, "monitor_h*" .. floating.fraction }, -- the same as SUPER + SHIFT + F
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

-- Which workspace each app opens on, the apps that always float, the games: set from Quickshell (the dock's right-click
-- menu, the hub's Window Rules page), kept by actions/rules.lua, which starts them as the desktop's own
require("actions.rules").apply()

-- The games (marked so in those rules) show each frame as soon as it's drawn, tearing rather than waiting for
-- the screen's refresh: less input lag. Only while the game is fullscreen; `hyprctl monitors` says
-- "activelyTearing" then.
hl.config({ general = { allow_tearing = true } })

-- the browser's picture-in-picture: as SUPER + P makes a window (actions/popout.lua), from the moment it opens
hl.window_rule({
	name = "browser-pip",
	match = { class = "^(zen)$", title = "^(Picture-in-Picture)$" },
	float = true,
	pin = true,
	-- where you are, not on the browser's workspace (its rule, actions/rules.lua, comes before)
	workspace = "unset",
	center = true,
	size = { "monitor_w*" .. popout.fraction, "monitor_h*" .. popout.fraction },
	keep_aspect_ratio = true,
})

-- hyprbars' own field is an error without it: the plugins come after the first load, which they have done again
if hl.plugin.hyprbars ~= nil then
	hl.window_rule({
		-- hyprbars has no inactive title color: titles are subtle (plugins.lua), the focused one gets Theme.text
		name = "titlebar-focused-text",
		match = { focus = true },
		["hyprbars:title_color"] = theme.rgb("text"),
	})
end
