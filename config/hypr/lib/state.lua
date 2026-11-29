-- The state files (~/.local/state/hypr), kept from one session to the next.
local M = {}

M.DIR = os.getenv("HOME") .. "/.local/state/hypr/"

-- the file `name` to write, its folder made when it's missing; nil when it can't be
function M.writer(name)
	local file = io.open(M.DIR .. name, "w")
	if file == nil then
		os.execute("mkdir -p '" .. M.DIR .. "'")
		file = io.open(M.DIR .. name, "w")
	end
	return file
end

return M
