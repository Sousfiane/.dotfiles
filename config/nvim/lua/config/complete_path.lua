-- File paths for the completion menu ('complete' in options.lua), once the text before the cursor has a /
-- in it (./, ~/, /etc/...). A module, so 'complete' can name it.

local M = {}

function M.complete(findstart, base)
	local line = vim.api.nvim_get_current_line():sub(1, vim.fn.col(".") - 1)
	local path = line:match("[%w%._~%-/]*$")
	if findstart == 1 then
		-- -3: no paths here, and no message about it
		return path:find("/") and #line - #path or -3
	end
	return vim.fn.getcompletion(base, "file")
end

return M
