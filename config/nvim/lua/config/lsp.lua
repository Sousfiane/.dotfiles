-- Neovim's own LSP and diagnostics: how diagnostics show, and what a buffer gets once a server attaches
-- (completion items, word highlights). Its keys are Neovim's: K, grn, gra, grr, gri, grt, gO, ]d and [d.
-- The servers themselves are in lua/plugins/mason.lua and lsp.lua, the <leader>g lists in
-- lua/plugins/telescope.lua.

vim.diagnostic.config({
	signs = {
		text = {
			[vim.diagnostic.severity.ERROR] = "",
			[vim.diagnostic.severity.WARN] = "",
			[vim.diagnostic.severity.INFO] = "",
			[vim.diagnostic.severity.HINT] = "",
		},
	},
	-- the cursor line's diagnostics, in full under it
	virtual_lines = { current_line = true },
	float = { header = "", prefix = "", suffix = "" },
	update_in_insert = true,
})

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

		highlight_references(buf, client)
	end,
})
