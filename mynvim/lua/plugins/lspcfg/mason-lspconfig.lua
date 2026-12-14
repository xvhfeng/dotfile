local plugin = {}

local function keymap()
	vim.keymap.set("n", "<leader>lb", "<C-o>", { desc = "返回上一个跳转位置" })
	vim.keymap.set("n", "ge", vim.diagnostic.open_float)
	vim.keymap.set("n", "[d", function() vim.diagnostic.jump({ count = -1, float = true }) end)
	vim.keymap.set("n", "]d", function() vim.diagnostic.jump({ count = 1, float = true }) end)
	vim.keymap.set("n", "gq", vim.diagnostic.setloclist)

	vim.api.nvim_create_autocmd("LspAttach", {
		group = vim.api.nvim_create_augroup("UserLspConfig", { clear = true }),
		callback = function(ev)
			vim.bo[ev.buf].omnifunc = "v:lua.vim.lsp.omnifunc"
			local opts = { buffer = ev.buf }
			local function lsp_map(keys, action, desc)
				for _, key in ipairs(keys) do
					vim.keymap.set("n", key, action, { buffer = ev.buf, desc = desc })
				end
			end
			lsp_map({ "gD", "<leader>lc" }, vim.lsp.buf.declaration, "跳转到声明")
			lsp_map({ "gd", "<leader>ld" }, vim.lsp.buf.definition, "跳转到定义")
			lsp_map({ "gi", "<leader>li" }, vim.lsp.buf.implementation, "跳转到实现")
			lsp_map({ "<leader>D", "<leader>ly" }, vim.lsp.buf.type_definition, "跳转到类型定义")
			lsp_map({ "gr", "<leader>lr" }, vim.lsp.buf.references, "查找引用")
			lsp_map({ "gk", "<leader>lh" }, vim.lsp.buf.hover, "显示悬浮文档")
			lsp_map({ "gK", "<leader>lk" }, vim.lsp.buf.signature_help, "显示函数签名")
			lsp_map({ "<leader>rn", "<leader>ln" }, vim.lsp.buf.rename, "重命名符号")
			vim.keymap.set({ "n", "v" }, "<leader>la", vim.lsp.buf.code_action, { buffer = ev.buf, desc = "代码操作" })
			vim.keymap.set("n", "<leader>wa", vim.lsp.buf.add_workspace_folder, opts)
			vim.keymap.set("n", "<leader>wd", vim.lsp.buf.remove_workspace_folder, opts)
			vim.keymap.set("n", "<leader>wL", function()
				print(vim.inspect(vim.lsp.buf.list_workspace_folders()))
			end, opts)
			vim.keymap.set({ "n", "v" }, "<space>ca", vim.lsp.buf.code_action, opts)
			vim.keymap.set("n", "<leader>fF", function()
				vim.lsp.buf.format({ async = true })
			end, opts)
		end,
	})
end

plugin.core = {
	"mason-org/mason-lspconfig.nvim",
	dependencies = {
		{ "mason-org/mason.nvim" },
		"neovim/nvim-lspconfig",
		"hrsh7th/cmp-nvim-lsp",
	},
	config = function()
		require("mason").setup()

		-- These capabilities apply to every server, including ones installed later by Mason.
		vim.lsp.config("*", {
			capabilities = require("cmp_nvim_lsp").default_capabilities(),
		})
		vim.lsp.config("lua_ls", {
			settings = {
				Lua = {
					runtime = { version = "LuaJIT" },
					diagnostics = { globals = { "vim" } },
				},
			},
		})
		vim.lsp.config("pylsp", {
			settings = { pylsp = { plugins = { pyflakes = { enabled = true } } } },
		})

		require("mason-lspconfig").setup({
			ensure_installed = {
				"lua_ls", "bashls", "jdtls", "clangd", "cmake", "eslint",
				"ts_ls", "marksman", "sqlls", "yamlls", "vimls",
				"gopls", "pylsp",
			},
			automatic_enable = true,
		})
		keymap()
	end,
}

return plugin
