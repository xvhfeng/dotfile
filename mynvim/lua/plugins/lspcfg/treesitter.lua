local plugin = {}

local parsers = {
	"vim", "dockerfile", "doxygen", "make", "awk", "bash", "c", "cmake", "cpp",
	"css", "diff", "gitignore", "go", "html", "http", "java", "javascript",
	"jsdoc", "lua", "markdown", "markdown_inline", "php", "python",
	"query", "rust", "sql", "tcl", "toml", "tsx", "typescript", "vue",
	"yaml", "json",
}

plugin.core = {
	"nvim-treesitter/nvim-treesitter",
	branch = "main",
	lazy = false,
	build = ":TSUpdate",
	dependencies = {
		{ "nvim-treesitter/nvim-treesitter-textobjects", branch = "main" },
	},
	config = function()
		-- Homebrew CLI 可能被 PATH 中旧版 npm 的 tree-sitter 同名命令遮蔽。
		local brew_cli = "/opt/homebrew/opt/tree-sitter-cli/bin"
		if vim.fn.executable(brew_cli .. "/tree-sitter") == 1 then
			vim.env.PATH = brew_cli .. ":" .. vim.env.PATH
		end
		local treesitter = require("nvim-treesitter")
		treesitter.setup()
		vim.treesitter.language.register("bash", { "sh", "zsh" })
		vim.treesitter.language.register("json", "jsonc")
		vim.treesitter.language.register("tsx", "typescriptreact")
		vim.treesitter.language.register("javascript", "javascriptreact")

		local function start_highlight(buf)
			if not vim.api.nvim_buf_is_loaded(buf) or vim.treesitter.highlighter.active[buf] then
				return
			end
			local filetype = vim.bo[buf].filetype
			local language = vim.treesitter.language.get_lang(filetype)
			if not language then
				return
			end
			local parser_ok, available = pcall(vim.treesitter.language.add, language)
			if not parser_ok or not available then
				return
			end
			local ok, err = pcall(vim.treesitter.start, buf, language)
			if not ok then
				vim.notify_once("Tree-sitter " .. language .. ": " .. err, vim.log.levels.WARN)
			end
		end
		vim.api.nvim_create_autocmd("FileType", {
			group = vim.api.nvim_create_augroup("UserTreesitterHighlight", { clear = true }),
			callback = function(args)
				start_highlight(args.buf)
			end,
		})

		-- 首次安装是异步的；完成后也为已经打开的缓冲区启用高亮。
		treesitter.install(parsers):await(function()
			vim.schedule(function()
				for _, buf in ipairs(vim.api.nvim_list_bufs()) do
					start_highlight(buf)
				end
			end)
		end)
	end,
}

return plugin

