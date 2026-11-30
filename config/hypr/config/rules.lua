local theme = require("lib.theme")
local floating = require("actions.floating")

-- hyprbars' own fields are errors without it: the plugins come after the first load, which they have done again
local bars = hl.plugin.hyprbars ~= nil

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
	size = { floating.size.x, floating.size.y }, -- the same as SUPER + SHIFT + F
})

hl.window_rule({
	-- the drop-down terminal (actions/dropterm.lua, which sizes it): on its own special workspace, without a title bar
	name = "drop-down-terminal",
	match = { class = "^" .. require("actions.dropterm").class .. "$" },
	float = true,
	workspace = "special:term",
	["hyprbars:no_bar"] = bars or nil,
})

-- Apps open where you are, next to the focused window in the strip, as macOS opens them on the current
-- Space: SUPER + B, C, E go to the app if it's open (bindings.lua), and ALT + Tab finds the rest; where an
-- app lives is up to you. One exception: games, below.

-- Gaming on 4: the launchers and the games. Steam, its web helper and every Proton game (steam_app_*,
-- also what Heroic's umu runs give, steam_app_default); Heroic; gamescope. Games that pick their own
-- class (native ones, a game run in plain Wine: its .exe) are listed by name, so other Wine programs
-- stay where they open
hl.window_rule({
	name = "gaming-on-ws4",
	match = { class = "(?i)^(steam.*|heroic|gamescope|cs2)$" },
	workspace = "4",
})

-- OBS gets background rendering
hl.window_rule({
	name = "obs-render-unfocused",
	match = { class = "^(obs)$" },
	render_unfocused = true,
})

hl.window_rule({
	name = "cs2-tearing",
	match = { class = "^(cs2)$" },
	immediate = true,
})

hl.layer_rule({
	name = "quickshell-rules",
	match = {
		namespace = "^(quickshell|qs-.*)$",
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

if bars then
	hl.window_rule({
		-- hyprbars has no inactive title color: titles are subtle (plugins.lua), the focused one gets Theme.text
		name = "titlebar-focused-text",
		match = { focus = true },
		["hyprbars:title_color"] = theme.rgb("text"),
	})
end
