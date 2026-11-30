-- How windows are placed and resized
hl.config({
	general = {
		layout = "scrolling",

		gaps_in = 4,
		gaps_out = 8,

		-- drag a window's edge to resize it (the grab zone reaches past the border: extend_border_grab_area)
		resize_on_border = true,
	},
})
