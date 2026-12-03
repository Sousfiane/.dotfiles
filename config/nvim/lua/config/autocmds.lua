-- Autocommands that need no plugin. The LSP ones are in lua/config/lsp.lua.

local group = vim.api.nvim_create_augroup("config", { clear = true })

vim.api.nvim_create_autocmd("TextYankPost", {
	group = group,
	desc = "Flash what was yanked",
	callback = function()
		vim.hl.on_yank({ higroup = "Search", timeout = 200 })
	end,
})

-- Treesitter highlighting, wherever a parser is there (Neovim ships a few, plugins/treesitter.lua installs
-- the rest)
vim.api.nvim_create_autocmd("FileType", {
	group = group,
	desc = "Start Treesitter highlighting",
	callback = function(args)
		local lang = vim.treesitter.language.get_lang(args.match)
		if lang and vim.treesitter.language.add(lang) then
			pcall(vim.treesitter.start, args.buf, lang)
		end
	end,
})
