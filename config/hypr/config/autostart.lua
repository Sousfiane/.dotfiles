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
		-- the floating terminal, as the Updates page's rebuild opens it: the step asks for sudo
		local theme = require("lib.theme")
		hl.exec_cmd(
			"uwsm-app -- xdg-terminal-exec --app-id="
				.. theme.classes.floatingTerminal
				.. " -- bash -c '\"$1\" plugins; echo; read -rsn1 -p \"Press a key to close\"' plugins "
				.. os.getenv("HOME")
				.. "/.dotfiles/install/install.sh"
		)
	end
end)
