-- Brackets and quotes closed as you type. Its <CR> (between brackets, the closing one on a line of its
-- own) is called from the completion <CR> in lua/config/keymaps.lua, hence map_cr = false.

vim.pack.add({ "https://github.com/windwp/nvim-autopairs" })

require("nvim-autopairs").setup({ map_cr = false })
