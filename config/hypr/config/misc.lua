hl.config({
	general = {
		allow_tearing = true, -- for the windows whose rule asks for it (rules.lua)
	},

	misc = {
		-- the lock screen is Quickshell's: if it crashes while locked, the one started again (by itself,
		-- or by its user service) takes the lock back, instead of Hyprland's "lock screen crashed" screen
		allow_session_lock_restore = true,
		force_default_wallpaper = 0,
		disable_hyprland_logo = true,
		render_unfocused_fps = 60,
		-- Quickshell turns the screens off when idle, and on again (services/session/Idle.qml): these are for when it
		-- restarted in between, and no longer knows they're off
		key_press_enables_dpms = true,
		mouse_move_enables_dpms = true,
	},

	xwayland = {
		force_zero_scaling = true,
		use_nearest_neighbor = false,
	},

	ecosystem = {
		no_update_news = true,
	},
})
