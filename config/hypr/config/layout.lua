-- How windows are placed and resized
hl.config({
	general = {
		layout = "scrolling",

		gaps_in = 4,
		gaps_out = 8,

		-- drag a window's edge to resize it (the grab zone reaches past the border: extend_border_grab_area)
		resize_on_border = true,
	},

	scrolling = {
		-- a new column takes ⅔ of the screen: one of the widths SUPER + R steps through (explicit_column_widths)
		column_width = 0.667,
		-- the focused column is brought to the middle of the screen, not just far enough to be seen
		focus_fit_method = 0,
	},
})
