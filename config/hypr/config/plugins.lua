local theme = require("lib.theme")

if hl.plugin.csgo_vulkan_fix ~= nil then
	hl.plugin.csgo_vulkan_fix.vkfix_app({ app = "cs2", w = 1280, h = 960 })
	hl.config({
		plugin = {
			csgo_vulkan_fix = {
				fix_mouse = true,
			},
		},
	})
end

-- Title bar on top of every window (hyprpm enable hyprbars). Its measurements and buttons are theme.json's, which
-- Quickshell's stand-in for it over a fullscreen window reads too (FullscreenTitleBar.qml). None in a merged theme
-- older than that: `theme apply` makes it anew.
local bar = theme.titleBar
if hl.plugin.hyprbars ~= nil and bar ~= nil then
	-- what a button does, to the window it was clicked on: the bar focuses it first
	local function run(action)
		return ("hyprctl eval 'require(\"actions.titlebar\").run(\"%s\")'"):format(action)
	end

	hl.config({
		plugin = {
			hyprbars = {
				bar_height = bar.height,
				bar_color = theme.rgba("base", theme.opacity.terminal), -- same as kitty's background
				-- blur the bar ourselves: without it, the blurred background shows through as blocky garbage
				bar_blur = true,
				col = { text = theme.rgb("subtle") }, -- the focused window gets theme text (rules.lua)
				bar_text_font = theme.font.mono, -- same as kitty
				bar_text_size = bar.textSize,
				bar_text_weight = bar.textWeight,
				bar_text_align = "center",
				bar_part_of_window = true,
				bar_precedence_over_border = true,
				bar_buttons_alignment = "right",
				bar_padding = bar.padding,
				bar_button_padding = bar.dotGap,
				inactive_button_color = theme.rgba("muted", bar.inactiveDotAlpha), -- unfocused windows get grey dots, like macOS
				-- fullscreen hides this bar: the way back is its stand-in under the quickshell bar (top edge)
				on_double_click = run("fullscreen"),
			},
		},
	})

	-- Buttons are placed from the edge inward: the first one added sits rightmost. Plain dots, no icons.
	for _, b in ipairs(bar.buttons) do
		hl.plugin.hyprbars.add_button({
			bg_color = theme.rgb(b.color),
			fg_color = theme.rgb("base"),
			size = bar.dotSize,
			icon = "",
			action = run(b.action),
		})
	end
end
