-- The cursor left where it is while `f` runs: Hyprland takes it to a window a dispatcher focuses, moves or swaps,
-- which suits the keyboard, not a hand on the mouse. Warping is set back as it was even when `f` fails.
local function still(f, ...)
	local warps = hl.get_config("cursor.no_warps")
	hl.config({ cursor = { no_warps = true } })
	local ok, err = pcall(f, ...)
	hl.config({ cursor = { no_warps = warps == true } })
	if not ok then
		error(err, 0)
	end
end

return { still = still }
