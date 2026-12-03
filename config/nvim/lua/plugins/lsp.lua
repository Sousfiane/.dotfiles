-- Language servers: Mason installs them, mason-lspconfig enables the installed ones, nvim-lspconfig has
-- their settings, and diagnostics, and the keymaps a buffer gets once a server attaches. The word
-- highlights are in lua/config/autocmds.lua.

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

-- The docs beside the completion menu: vim.lsp.completion puts them in a window through nvim__complete_set,
-- which Neovim makes without a border (no option sets one, no event sees it open) and places as if the
-- menu had none ('pumborder'), its edge under the menu's. Given a border here, and moved out from under the
-- menu. If a Neovim update renames that function, the docs are just as Neovim draws them
local function frame_docs(win)
	local pum = vim.fn.pum_getpos()
	if not pum.col then
		return
	end
	local config = vim.api.nvim_win_get_config(win)
	-- the menu's outer columns, its border included
	local left = pum.col - 1
	local right = pum.col + pum.width + (pum.scrollbar and 1 or 0)
	local col, width
	if config.col >= pum.col then
		col = right + 1
		width = math.min(config.width, vim.o.columns - col - 2)
	else
		width = math.min(config.width, left - 2)
		col = left - width - 2
	end
	if width < 10 then
		return
	end
	config.col, config.width, config.border = col, width, "rounded"
	vim.api.nvim_win_set_config(win, config)
	-- long lines wrap between words
	vim.wo[win].linebreak = true
end

local complete_set = vim.api.nvim__complete_set
if complete_set then
	---@diagnostic disable-next-line: duplicate-set-field
	vim.api.nvim__complete_set = function(...)
		local windata = complete_set(...)
		local win = windata and windata.winid
		if win and vim.api.nvim_win_is_valid(win) then
			frame_docs(win)
		end
		return windata
	end
end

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
		-- the server's items in the completion menu (config/options.lua), and what accepting one does: its
		-- snippet, its imports
		vim.lsp.completion.enable(true, event.data.client_id, event.buf, { autotrigger = true })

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
