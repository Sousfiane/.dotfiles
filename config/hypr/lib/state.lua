-- The state files (~/.local/state/hypr), kept from one session to the next.
local M = {}

M.DIR = os.getenv("HOME") .. "/.local/state/hypr/"

-- what the file `name` holds, nil when it isn't there; in `dir` instead of DIR when given
function M.read(name, dir)
	local file = io.open((dir or M.DIR) .. name, "r")
	if file == nil then
		return nil
	end
	local text = file:read("a")
	file:close()
	return text
end

-- its first line, nil when it has none
function M.line(name, dir)
	return (M.read(name, dir) or ""):match("^[^\n]+")
end

-- writes the file `name`, its folder made when it's missing; false when it can't be
function M.write(name, text)
	local file = io.open(M.DIR .. name, "w")
	if file == nil then
		os.execute("mkdir -p '" .. M.DIR .. "'")
		file = io.open(M.DIR .. name, "w")
	end
	if file == nil then
		return false
	end
	file:write(text)
	file:close()
	return true
end

return M
