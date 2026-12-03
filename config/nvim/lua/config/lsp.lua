-- Neovim's own LSP and diagnostics: how diagnostics show, the docs beside the completion menu, and what a
-- buffer gets once a server attaches (completion items, keymaps, word highlights). The servers themselves
-- (Mason, their settings) are in lua/plugins/lsp.lua, the <leader>g lists in lua/plugins/telescope.lua.

vim.diagnostic.config({
	signs = {
		text = {
			[vim.diagnostic.severity.ERROR] = "",
			[vim.diagnostic.severity.WARN] = "",
			[vim.diagnostic.severity.INFO] = "",
			[vim.diagnostic.severity.HINT] = "",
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

-- the other uses of the word under the cursor, while it rests there
local function highlight_references(buf, client)
	if not client:supports_method("textDocument/documentHighlight", buf) then
		return
	end
	local highlight = vim.api.nvim_create_augroup("lsp-highlight-" .. buf, { clear = true })
	vim.api.nvim_create_autocmd({ "CursorHold", "CursorHoldI" }, {
		group = highlight,
		buffer = buf,
		callback = vim.lsp.buf.document_highlight,
	})
	vim.api.nvim_create_autocmd({ "CursorMoved", "CursorMovedI" }, {
		group = highlight,
		buffer = buf,
		callback = vim.lsp.buf.clear_references,
	})
	vim.api.nvim_create_autocmd("LspDetach", {
		group = highlight,
		buffer = buf,
		callback = function(detached)
			-- another server leaving this buffer (eslint, next to ts_ls) changes nothing
			if detached.data.client_id ~= client.id then
				return
			end
			vim.lsp.buf.clear_references()
			vim.api.nvim_del_augroup_by_id(highlight)
		end,
	})
end

vim.api.nvim_create_autocmd("LspAttach", {
	group = vim.api.nvim_create_augroup("config-lsp", { clear = true }),
	callback = function(event)
		local buf = event.buf
		local client = assert(vim.lsp.get_client_by_id(event.data.client_id))

		-- the server's items in the completion menu (config/options.lua), and what accepting one does: its
		-- snippet, its imports
		vim.lsp.completion.enable(true, client.id, buf, { autotrigger = true })

		local function map(lhs, rhs, desc)
			vim.keymap.set("n", lhs, rhs, { buffer = buf, desc = desc })
		end
		map("K", vim.lsp.buf.hover, "Hover documentation")
		map("<leader>ca", vim.lsp.buf.code_action, "Code action")
		map("<leader>rn", vim.lsp.buf.rename, "Rename symbol")

		highlight_references(buf, client)
	end,
})
