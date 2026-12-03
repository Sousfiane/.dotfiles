-- Language servers: Mason installs them, mason-lspconfig enables the installed ones, nvim-lspconfig has
-- their settings. What a buffer gets once one attaches, and diagnostics, are Neovim's own
-- (lua/config/lsp.lua); the <leader>g lists are Telescope's (lua/plugins/telescope.lua).

vim.pack.add({
	"https://github.com/mason-org/mason.nvim",
	"https://github.com/mason-org/mason-lspconfig.nvim",
	"https://github.com/neovim/nvim-lspconfig",
})

-- a completed function comes with its brackets and arguments, as a snippet to fill in
vim.lsp.config("lua_ls", {
	settings = {
		Lua = {
			diagnostics = { globals = { "vim" } },
			completion = { callSnippet = "Replace" },
		},
	},
})
vim.lsp.config("ts_ls", {
	settings = {
		typescript = { suggest = { completeFunctionCalls = true } },
		javascript = { suggest = { completeFunctionCalls = true } },
	},
})

require("mason").setup()
require("mason-lspconfig").setup({
	ensure_installed = { "lua_ls", "ts_ls", "html", "cssls", "clangd", "eslint" },
	-- stylua is in Mason for conform (format.lua); as a language server too, it formatted Lua a second time
	automatic_enable = { exclude = { "stylua" } },
})
