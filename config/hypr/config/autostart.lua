-- Only Hyprland's plugins. What runs in the background (Quickshell, the session guard, the clipboard history, the
-- Bluetooth agent, EasyEffects) is user services, which uwsm starts with the session and systemd restarts if they crash
-- (install/units, install/steps/services.sh).
hl.on("hyprland.start", function()
	-- the plugins (plugins.lua), once hyprpm has them; at the first login it doesn't yet, since hyprpm builds
	-- them for the running Hyprland: a terminal runs install.sh's plugins step (it asks for sudo)
	local user = os.getenv("USER") or ""
	local state = io.open("/var/cache/hyprpm/" .. user .. "/hyprland-plugins/state.toml")
	if state then
		state:close()
		hl.exec_cmd("hyprpm reload -n") -- -n: says so once they are (actions/notify.lua)
	else
		hl.exec_cmd("uwsm-app -- kitty --hold -e " .. os.getenv("HOME") .. "/.dotfiles/install/install.sh plugins")
	end
end)
