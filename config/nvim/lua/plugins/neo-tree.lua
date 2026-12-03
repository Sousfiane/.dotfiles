-- The file tree, on the left, toggled with <leader>pv.

-- it replaces netrw (still there if neo-tree fails to load: netrw only loads once init.lua is done)
vim.g.loaded_netrw = 1
vim.g.loaded_netrwPlugin = 1

vim.pack.add({
	"https://github.com/nvim-lua/plenary.nvim",
	"https://github.com/nvim-tree/nvim-web-devicons",
	"https://github.com/MunifTanjim/nui.nvim",
	{ src = "https://github.com/nvim-neo-tree/neo-tree.nvim", version = "v3.x" },
})

require("neo-tree").setup({
	close_if_last_window = true,
	filesystem = {
		use_libuv_file_watcher = true,
		follow_current_file = {
			enabled = true,
		},
	},
})

-- git marks in the tree follow what gitsigns sees (a hunk staged, a file saved). neo-tree waits a little
-- and runs one `git status` for a burst of these
vim.api.nvim_create_autocmd("User", {
	group = vim.api.nvim_create_augroup("neo-tree-gitsigns", { clear = true }),
	pattern = "GitSignsUpdate",
	callback = function()
		local events = require("neo-tree.events")
		events.fire_event(events.GIT_EVENT)
	end,
})

-- it shares the left side with the undo tree (<leader>u, config/keymaps.lua): opening one closes the other
vim.keymap.set("n", "<leader>pv", function()
	for _, win in ipairs(vim.api.nvim_tabpage_list_wins(0)) do
		if vim.bo[vim.api.nvim_win_get_buf(win)].filetype == "nvim-undotree" then
			vim.api.nvim_win_close(win, true)
		end
	end
	vim.cmd("Neotree filesystem reveal left toggle")
end, { desc = "Toggle file tree" })
vim.api.nvim_create_autocmd("FileType", {
	group = vim.api.nvim_create_augroup("neo-tree-undotree", { clear = true }),
	pattern = "nvim-undotree",
	callback = function()
		vim.cmd("Neotree filesystem close")
	end,
})
