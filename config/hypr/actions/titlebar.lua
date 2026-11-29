-- What a title bar's buttons do, by the name theme.json's titleBar.buttons gives them: run by hyprbars
-- (config/plugins.lua) and by Quickshell's stand-in for it over a fullscreen window (FullscreenTitleBar.qml).
-- Both also run "fullscreen" when double-clicked.
local floating = require("actions.floating")
local popout = require("actions.popout")

local M = {}

local actions = {
	close = function(w)
		hl.dispatch(hl.dsp.window.close({ window = w }))
	end,
	fullscreen = function(w)
		hl.dispatch(hl.dsp.window.fullscreen({ window = w }))
	end,
	float = floating.toggle,
	popout = popout.toggle,
}

-- runs `name` on `w` (the active window without one)
function M.run(name, w)
	w = w or hl.get_active_window()
	if w ~= nil and actions[name] ~= nil then
		actions[name](w)
	end
end

return M
