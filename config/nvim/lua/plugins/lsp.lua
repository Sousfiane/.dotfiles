-- Language servers: Mason installs them (mason.lua), nvim-lspconfig has their settings, and the ones
-- below are enabled. What a buffer gets once one attaches, and diagnostics, are Neovim's own
-- (lua/config/lsp.lua); the <leader>g lists are Telescope's (lua/plugins/telescope.lua).

vim.pack.add({ "https://github.com/neovim/nvim-lspconfig" })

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

vim.lsp.enable({ "lua_ls", "ts_ls", "html", "cssls", "clangd", "eslint", "bashls", "qmlls" })
