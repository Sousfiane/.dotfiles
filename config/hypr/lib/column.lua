-- The tiled windows sharing a window's left edge, top to bottom: its column (Hyprland doesn't report columns).
return function(w)
	local list = {}
	for _, o in ipairs(hl.get_windows({ workspace = w.workspace, floating = false, mapped = true })) do
		if o.at.x == w.at.x then
			list[#list + 1] = o
		end
	end
	table.sort(list, function(a, b)
		return a.at.y < b.at.y
	end)
	return list
end
