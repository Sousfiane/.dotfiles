-- Keyboard, mouse and touchpad, with what the hub's Mouse & Keyboard page changed on top (actions/input.lua)
require("actions.input").apply({
	kb_layout = "fr",

	accel_profile = "flat",

	-- its own, whatever the mouse's are
	touchpad = {
		sensitivity = 0,
		accel_profile = "adaptive",
	},
})
