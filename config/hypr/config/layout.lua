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
		-- a new column takes the whole screen; SUPER + SHIFT + W switches it to half (actions/colwidth.lua)
		column_width = 1.0,
		-- the focused column is brought just far enough to be seen, so the first one stays against the left edge
		focus_fit_method = 1,
	},
})
