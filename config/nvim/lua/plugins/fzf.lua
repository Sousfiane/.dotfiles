-- Fuzzy finding through fzf: files, grep, LSP lists, and every vim.ui.select (code actions...).
-- Finding is under <leader>p, the LSP lists under <leader>g. Needs fzf (and rg, fd) on the PATH.

vim.pack.add({ "https://github.com/ibhagwan/fzf-lua" })

local fzf = require("fzf-lua")
fzf.setup({})
-- vim.ui.select as a small window, like Telescope's dropdown was
fzf.register_ui_select({ winopts = { height = 0.4, width = 0.5 } })

local map = vim.keymap.set
map("n", "<leader>pf", fzf.files, { desc = "Find files" })
map("n", "<C-p>", fzf.git_files, { desc = "Find git files" })
map("n", "<leader>pWs", fzf.grep_cWORD, { desc = "Search WORD under cursor" })
map("n", "<leader>ps", fzf.grep, { desc = "Grep" })
map("n", "<leader>el", fzf.diagnostics_document, { desc = "List buffer diagnostics" })

-- the LSP lists, only in buffers with a server
vim.api.nvim_create_autocmd("LspAttach", {
	group = vim.api.nvim_create_augroup("fzf-lsp", { clear = true }),
	callback = function(event)
		local function lsp_map(lhs, picker, desc)
			map("n", lhs, picker, { buffer = event.buf, desc = desc })
		end
		lsp_map("<leader>gd", fzf.lsp_definitions, "Go to definition")
		lsp_map("<leader>gr", fzf.lsp_references, "References")
		lsp_map("<leader>gi", fzf.lsp_implementations, "Implementations")
		lsp_map("<leader>gs", fzf.lsp_document_symbols, "Document symbols")
		lsp_map("<leader>ws", fzf.lsp_live_workspace_symbols, "Workspace symbols")
	end,
})
