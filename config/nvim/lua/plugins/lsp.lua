-- Language servers: Mason installs them, mason-lspconfig enables the installed ones, nvim-lspconfig has
-- their settings, and diagnostics, and the keymaps a buffer gets once a server attaches. The word
-- highlights are in lua/config/autocmds.lua.

vim.pack.add({
	"https://github.com/mason-org/mason.nvim",
	"https://github.com/mason-org/mason-lspconfig.nvim",
	"https://github.com/neovim/nvim-lspconfig",
})

-- every server gets the capabilities nvim-cmp adds (snippets, more completion details)
vim.lsp.config("*", { capabilities = require("cmp_nvim_lsp").default_capabilities() })
vim.lsp.config("lua_ls", {
	settings = {
		Lua = {
			diagnostics = { globals = { "vim" } },
		},
	},
})

require("mason").setup()
require("mason-lspconfig").setup({
	ensure_installed = { "lua_ls", "ts_ls", "html", "cssls", "clangd", "eslint" },
	-- stylua is in Mason for conform (format.lua); as a language server too, it formatted Lua a second time
	automatic_enable = { exclude = { "stylua" } },
})

vim.diagnostic.config({
	signs = {
		text = {
			[vim.diagnostic.severity.ERROR] = "",
			[vim.diagnostic.severity.WARN] = "",
			[vim.diagnostic.severity.INFO] = "",
			[vim.diagnostic.severity.HINT] = "",
		},
	},
	float = { header = "", prefix = "", suffix = "" },
	update_in_insert = true,
	-- jumping to a diagnostic (]d, [d, <leader>en, <leader>ep) shows it
	jump = {
		on_jump = function(_, bufnr)
			vim.diagnostic.open_float({ bufnr = bufnr, scope = "cursor", focus = false })
		end,
	},
})

-- <leader>g, only in buffers with a server. The lists are Telescope's, looked up when the key is pressed,
-- so the rest still works if Telescope doesn't load
local function telescope(picker)
	return function()
		require("telescope.builtin")[picker]()
	end
end

vim.api.nvim_create_autocmd("LspAttach", {
	group = vim.api.nvim_create_augroup("lsp-keymaps", { clear = true }),
	callback = function(event)
		local function map(lhs, rhs, desc)
			vim.keymap.set("n", lhs, rhs, { buffer = event.buf, desc = desc })
		end
		map("K", vim.lsp.buf.hover, "Hover documentation")
		map("<leader>ca", vim.lsp.buf.code_action, "Code action")
		map("<leader>rn", vim.lsp.buf.rename, "Rename symbol")
		map("<leader>gd", telescope("lsp_definitions"), "Go to definition")
		map("<leader>gr", telescope("lsp_references"), "References")
		map("<leader>gi", telescope("lsp_implementations"), "Implementations")
		map("<leader>gs", telescope("lsp_document_symbols"), "Document symbols")
		map("<leader>ws", telescope("lsp_dynamic_workspace_symbols"), "Workspace symbols")
	end,
})
