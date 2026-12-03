-- Keymaps that need no plugin. A plugin's keymaps are in its file in lua/plugins, set up with it, so one
-- that fails to load takes only its own keymaps with it.

local map = vim.keymap.set

-- ---------- editing ----------

-- moving around
map("v", "J", ":m '>+1<CR>gv=gv", { desc = "Move selection down" })
map("v", "K", ":m '<-2<CR>gv=gv", { desc = "Move selection up" })
map("n", "J", "mzJ`z", { desc = "Join lines without moving cursor" })
map("n", "<C-d>", "<C-d>zz", { desc = "Page down and center cursor" })
map("n", "<C-u>", "<C-u>zz", { desc = "Page up and center cursor" })
map("n", "n", "nzzzv", { desc = "Next search result and center" })
map("n", "N", "Nzzzv", { desc = "Previous search result and center" })

-- clipboard and deleting
map("x", "<leader>p", [["_dP]], { desc = "Paste over selection without yanking" })
map({ "n", "v" }, "<leader>y", [["+y]], { desc = "Yank to system clipboard" })
map("n", "<leader>Y", [["+Y]], { desc = "Yank line to system clipboard" })
map({ "n", "v" }, "<leader>d", [["_d]], { desc = "Delete without yanking" })

-- windows
map("n", "<C-h>", "<C-w>h", { desc = "Move to left window" })
map("n", "<C-j>", "<C-w>j", { desc = "Move to window below" })
map("n", "<C-k>", "<C-w>k", { desc = "Move to window above" })
map("n", "<C-l>", "<C-w>l", { desc = "Move to right window" })

-- commands
map("n", "<C-n>", "<cmd>silent !tmux neww tmux-sessionizer<CR>", { desc = "Open tmux-sessionizer" })
map(
	"n",
	"<leader>s",
	[[:%s/\<<C-r><C-w>\>/<C-r><C-w>/gI<Left><Left><Left>]],
	{ desc = "Search and replace word under cursor" }
)
map("n", "<leader>x", "<cmd>!chmod +x %:S<CR>", { silent = true, desc = "Make current file executable" })

-- the undo history as a tree (Neovim's own, an optional package), on the left like the file tree
map("n", "<leader>u", function()
	vim.cmd.packadd("nvim.undotree")
	-- from a side panel (the file tree...), the tree of a file's window: a panel's buffer has no undo
	-- history, and can be wiped while the tree still points at it
	if vim.bo.buftype ~= "" and not vim.b.nvim_is_undotree then
		for _, win in ipairs(vim.api.nvim_tabpage_list_wins(0)) do
			if vim.bo[vim.api.nvim_win_get_buf(win)].buftype == "" then
				vim.api.nvim_set_current_win(win)
				break
			end
		end
	end
	-- winfixwidth: it keeps its width when a window next to it closes
	require("undotree").open({ command = "topleft 40vnew | setlocal winfixwidth" })
end, { desc = "Toggle undo tree" })

-- ---------- completion: like nvim-cmp's keys (<C-e> closes the menu, as it does by default) ----------

-- the first item when none is selected, like nvim-cmp's confirm({ select = true }). <C-y> and not <CR>:
-- only it makes the language server's side effects happen (snippet, imports)
map("i", "<CR>", function()
	if vim.fn.pumvisible() == 1 then
		return vim.keycode(vim.fn.complete_info({ "selected" }).selected == -1 and "<C-n><C-y>" or "<C-y>")
	end
	-- autopairs' own <CR>: between brackets, the closing one goes on a line of its own. It returns keys
	-- already translated, hence replace_keycodes = false and vim.keycode above
	local ok, autopairs = pcall(require, "nvim-autopairs")
	return ok and autopairs.autopairs_cr() or vim.keycode("<CR>")
end, { expr = true, replace_keycodes = false, desc = "Accept completion" })

map("i", "<C-Space>", function()
	if #vim.lsp.get_clients({ bufnr = 0, method = "textDocument/completion" }) > 0 then
		vim.lsp.completion.get()
	else
		vim.api.nvim_feedkeys(vim.keycode("<C-n>"), "n", false)
	end
end, { desc = "Open completion" })

-- scrolls the docs beside the menu; without them, the key does what it does in insert mode
local function scroll_docs(lines)
	return function()
		-- the docs window only comes back with "selected", not when asked for by name
		local win = vim.fn.complete_info({ "selected" }).preview_winid
		if not win or not vim.api.nvim_win_is_valid(win) then
			return lines > 0 and "<C-f>" or "<C-b>"
		end
		vim.schedule(function()
			vim.api.nvim_win_call(win, function()
				vim.cmd.normal({ math.abs(lines) .. vim.keycode(lines > 0 and "<C-e>" or "<C-y>"), bang = true })
			end)
		end)
		return ""
	end
end
map("i", "<C-f>", scroll_docs(4), { expr = true, desc = "Scroll docs down" })
map("i", "<C-b>", scroll_docs(-4), { expr = true, desc = "Scroll docs up" })
