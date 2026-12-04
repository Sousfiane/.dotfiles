-- The cursor left where it is while `f` runs: Hyprland takes it to a window a dispatcher focuses, moves or swaps,
-- which suits the keyboard, not a hand on the mouse. Warping is set back as it was even when `f` fails.
local options = require("lib.options")

local function still(f, ...)
	options.with({ cursor = { no_warps = true } }, f, ...)
end

return { still = still }
