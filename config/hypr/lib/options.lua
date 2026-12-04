-- Options set for a while: `values` (as hl.config takes them) while `f` runs, then each set back as it was, even when
-- `f` fails (the error passed on).
local M = {}

-- `values` flattened: { { "cursor.no_warps", true }, ... }
local function flat(t, prefix, out)
	for k, v in pairs(t) do
		if type(v) == "table" then
			flat(v, prefix .. k .. ".", out)
		else
			out[#out + 1] = { prefix .. k, v }
		end
	end
	return out
end

-- "cursor.no_warps", v -> { cursor = { no_warps = v } }
local function nested(key, v)
	local t = v
	for part in key:reverse():gmatch("[^.]+") do
		t = { [part:reverse()] = t }
	end
	return t
end

function M.with(values, f, ...)
	local was = {}
	for i, kv in ipairs(flat(values, "", {})) do
		local old = hl.get_config(kv[1])
		if type(kv[2]) == "boolean" then
			old = old == true -- (nil before it's ever been set)
		end
		was[i] = nested(kv[1], old)
	end
	hl.config(values)
	local ok, err = pcall(f, ...)
	for _, v in ipairs(was) do
		hl.config(v)
	end
	if not ok then
		error(err, 0)
	end
end

return M
