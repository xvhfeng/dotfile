local plugin = {}

plugin.core = {
	"ahmedkhalf/project.nvim",
	dependencies = { "nvim-telescope/telescope.nvim" },
	config = function()
		require("project_nvim").setup({
			manual_mode = false,
			detection_methods = { "lsp", "pattern" },
			patterns = {
				".git", ".hg", ".svn", ".project", ".root", ".projx",
				"Makefile", "go.mod", "Cargo.toml", "package.json",
			},
			scope_chdir = "global",
			silent_chdir = true,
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
