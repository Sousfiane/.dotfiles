-- Messages, the command line and LSP docs in floating windows.

vim.pack.add({
	"https://github.com/MunifTanjim/nui.nvim",
	"https://github.com/folke/noice.nvim",
})

require("noice").setup({
	cmdline = {
		view = "cmdline",
	},
	-- the completion menu stays Neovim's own: drawn by noice, Neovim no longer knows where it is and puts
	-- the docs beside it at the left edge, under it
	popupmenu = { enabled = false },
	lsp = {
		override = {
			["vim.lsp.util.convert_input_to_markdown_lines"] = true,
			["vim.lsp.util.stylize_markdown"] = true,
		},
	},
	presets = {
		lsp_doc_border = true,
	},
})
