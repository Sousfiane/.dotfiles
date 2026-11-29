-- How windows look: borders, corners, shadow, blur (the title bars: plugins.lua)
local theme = require("lib.theme")

hl.config({
	general = {
		-- 1px border in the quickshell bar underline colour (Theme.line = muted); the hyprbars title bar shows focus
		border_size = 1,
		col = { active_border = theme.rgb("muted"), inactive_border = theme.rgb("muted") },
	},

	decoration = {
		rounding = theme.radius.large, -- the corners of every surface, the shell's too (Theme.radiusLarge)
		rounding_power = 2,

		active_opacity = 1.0,
		inactive_opacity = 1.0,

		shadow = {
			-- soft and diffuse so no dark ring hugs the border (keeps it the same colour as the bar underline)
			enabled = true,
			range = 16,
			render_power = 2,
			color = "rgba(00000038)",
			offset = "0 3",
		},

		blur = {
			enabled = true,
			size = 6,
			passes = 3,

			vibrancy = 0.1696,
		},
	},
})
