local plugin = {}

plugin.core = {
	"ahmedkhalf/project.nvim",
	dependencies = { "nvim-telescope/telescope.nvim" },
	config = function()
		-- project.nvim 旧版使用已移除的 vim.lsp.buf_get_clients。
		local project = require("project_nvim.project")
		project.find_lsp_root = function()
			local filetype = vim.bo.filetype
			local ignored = require("project_nvim.config").options.ignore_lsp
			for _, client in ipairs(vim.lsp.get_clients({ bufnr = 0 })) do
				local filetypes = client.config.filetypes
				if filetypes and vim.tbl_contains(filetypes, filetype) and not vim.tbl_contains(ignored, client.name) then
					return client.config.root_dir, client.name
				end
			end
		end
		require("project_nvim").setup({
			manual_mode = true,
			detection_methods = { "lsp", "pattern" },
			patterns = {
				".git", ".hg", ".svn", ".project", ".root", ".projx",
				"Makefile", "go.mod", "Cargo.toml", "package.json",
			},
			scope_chdir = "global",
			silent_chdir = true,
		})
		local group = vim.api.nvim_create_augroup("ProjectWorkspaceDiscovery", { clear = true })
		vim.api.nvim_create_autocmd("BufReadPost", {
			group = group,
			callback = function(args)
				vim.schedule(function()
					if vim.api.nvim_get_current_buf() == args.buf then
						project.on_buf_enter()
					end
				end)
			end,
		})
		vim.api.nvim_create_autocmd("VimEnter", {
			group = group,
			once = true,
			callback = function() project.on_buf_enter() end,
		})
		require("telescope").load_extension("projects")
	end,
}

plugin.mapping = {
	keymaps = {
		{
			tag = { "<leader>f", "项目工作区", true },
			keymaps = {
				{
					"n",
					"p",
					function()
						require("telescope").extensions.projects.projects({})
					end,
					"切换项目工作区",
				},
				{
					"n",
					"P",
					function()
						require("project_nvim.project").add_project_manually()
					end,
					"手动添加当前目录为项目",
				},
			},
		},
	},
}

--[[

f   <c-f>   find_project_files
b   <c-b>   browse_project_files
d   <c-d>   delete_project
s   <c-s>   search_in_project_files
r   <c-r>   recent_project_files
w   <c-w>   change_working_directory


--]]
return plugin
