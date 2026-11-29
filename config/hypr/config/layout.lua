-- How windows are placed and resized
hl.config({
	general = {
		layout = "scrolling",

		gaps_in = 4,
		gaps_out = 8,

		-- drag a window's edge to resize it; the grab zone reaches 15px past the 1px border
		resize_on_border = true,
		extend_border_grab_area = 15,
	},
})
