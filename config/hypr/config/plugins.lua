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

-- Title bar on top of every window (hyprpm enable hyprbars)
if hl.plugin.hyprbars ~= nil then
	hl.config({
		plugin = {
			hyprbars = {
				bar_height = 28,
				bar_color = theme.rgba("base", theme.opacity.terminal), -- same as kitty's background
				-- blur the bar ourselves: without it, the blurred background shows through as blocky garbage
				bar_blur = true,
				col = { text = theme.rgb("subtle") }, -- the focused window gets theme text (rules.lua)
				bar_text_font = theme.font.mono, -- same as kitty
				bar_text_size = 12,
				bar_text_weight = "semibold",
				bar_text_align = "center",
				bar_part_of_window = true,
				bar_precedence_over_border = true,
				bar_buttons_alignment = "right",
				bar_padding = 8,
				bar_button_padding = 8,
				inactive_button_color = theme.rgba("muted", 0.5), -- unfocused windows get grey dots, like macOS
				-- fullscreen hides this bar: the way back is the button in the quickshell bar (top edge)
				on_double_click = "hyprctl dispatch 'hl.dsp.window.fullscreen()'",
			},
		},
	})

	-- Buttons are placed from the edge inward: the first one added sits rightmost. Plain dots, no icons.
	-- A Lua function is a valid dispatch: the last two are SUPER + SHIFT + F's and SUPER + P's own toggles.
	local buttons = {
		{ color = "love", action = "hl.dsp.window.close()" },
		{ color = "gold", action = "hl.dsp.window.fullscreen()" },
		{ color = "foam", action = 'require("actions.floating").toggle' },
		{ color = "iris", action = 'require("actions.popout").toggle' },
	}
	for _, b in ipairs(buttons) do
		hl.plugin.hyprbars.add_button({
			bg_color = theme.rgb(b.color),
			fg_color = theme.rgb("base"),
			size = 12,
			icon = "",
			action = "hyprctl dispatch '" .. b.action .. "'",
		})
	end
end
