-- How windows are placed and resized: Hyprland's master layout, a main window on the left and the others stacked on
-- the right, one under the other. One window alone takes the whole screen.
hl.config({
	general = {
		layout = "master",

		gaps_in = 4,
		gaps_out = 8,

		-- drag a window's edge to resize it (the grab zone reaches past the border: extend_border_grab_area); between
		-- the main window and the stack, it moves the split
		resize_on_border = true,
	},

	master = {
		mfact = 0.5, -- the main window's share of the width (SUPER + R / SUPER + CTRL + R change it)
		new_status = "slave", -- a new window joins the stack, the main window stays
		new_on_top = false, -- at its bottom
	},

	binds = {
		-- a tiled window dragged out of the layout stays where it was grabbed, not centred on the cursor: held by its
		-- title bar, it stays held there (actions/snap.lua floats it once let go)
		drag_center_window = false,
	},
})
