-- Editor options, set before anything else so plugins see them.

vim.g.mapleader = " "

-- neo-tree is the file browser
vim.g.loaded_netrw = 1
vim.g.loaded_netrwPlugin = 1

vim.o.number = true
vim.o.relativenumber = true

vim.o.tabstop = 4
vim.o.softtabstop = 4
vim.o.shiftwidth = 4
vim.o.expandtab = true

vim.o.hlsearch = false
vim.o.incsearch = true
-- case-insensitive, unless the search has a capital letter
vim.o.ignorecase = true
vim.o.smartcase = true

-- the undo history survives closing the file (in ~/.local/state/nvim/undo), so undotree shows all of it
vim.o.undofile = true

vim.o.termguicolors = true

vim.o.scrolloff = 8
vim.o.signcolumn = "yes"
vim.o.winborder = "rounded"

-- how long the cursor rests before CursorHold: the diagnostic float and LSP word highlights (autocmds.lua).
-- 50 made the float flash up on every pause
vim.o.updatetime = 250

vim.o.fillchars = "eob: "

-- completion: Neovim's own menu, opening as you type. The language server's items (enabled in
-- plugins/lsp.lua) come first, then words from this buffer, other windows and other buffers, then file
-- paths (config/complete_path.lua). Its keys are in keymaps.lua
vim.o.autocomplete = true
vim.o.complete = "o,.,w,b,Fv:lua.require'config.complete_path'.complete"
-- popup: the selected item's docs beside the menu (its border is set in plugins/lsp.lua)
vim.o.completeopt = "menuone,noselect,popup,fuzzy"
vim.o.pumborder = "rounded"
vim.o.pumheight = 15

-- the dotfiles keep home files without their dot (home/zprofile is linked as ~/.zprofile): Neovim knows
-- `zshrc` with or without it, but not `zprofile`
vim.filetype.add({ filename = { zprofile = "zsh" } })
