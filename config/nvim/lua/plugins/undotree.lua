-- The undo history as a tree, toggled with <leader>u.

vim.g.undotree_SplitWidth = 40

vim.pack.add({ "https://github.com/mbbill/undotree" })

-- it takes neo-tree's place: opening it closes neo-tree (if neo-tree is there at all)
vim.keymap.set("n", "<leader>u", function()
	pcall(vim.cmd, "Neotree filesystem close")
	vim.cmd.UndotreeToggle()
end, { desc = "Toggle undo tree" })
