-- Mason installs the language servers (enabled in lsp.lua) and formatters (format.lua) below, in the
-- background, when one is missing: a fresh machine gets them all, root or not.

vim.pack.add({ "https://github.com/mason-org/mason.nvim" })

-- Mason's package names, not lspconfig's
local packages = {
	"lua-language-server",
	"typescript-language-server",
	"html-lsp",
	"css-lsp",
	"clangd",
	"eslint-lsp",
	"bash-language-server",
	"qmlls",
	"stylua",
	"clang-format",
	"prettierd",
	"prettier",
}

require("mason").setup()

local registry = require("mason-registry")
registry.refresh(vim.schedule_wrap(function()
	for _, name in ipairs(packages) do
		local ok, pkg = pcall(registry.get_package, name)
		if not ok then
			vim.notify("mason: no package " .. name, vim.log.levels.WARN)
		elseif not pkg:is_installed() and not pkg:is_installing() then
			pkg:install()
		end
	end
end))
