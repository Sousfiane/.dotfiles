-- The shell's floating terminal, as a command: its class is what config/rules.lua floats. `command`: what runs in it,
-- as a shell writes it, instead of the shell itself
local theme = require("lib.theme")

local function floating(command)
	local open = "uwsm-app -- xdg-terminal-exec --app-id=" .. theme.classes.floatingTerminal
	return command and open .. " -- " .. command or open
end

return { floating = floating }
