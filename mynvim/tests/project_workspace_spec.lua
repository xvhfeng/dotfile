local project_config = require("project_nvim.config").options

assert(project_config.manual_mode == true, "project selection must survive buffer switches")
assert(#vim.api.nvim_get_autocmds({ group = "ProjectWorkspaceDiscovery", event = "BufReadPost" }) == 1, "new files must trigger project discovery")
assert(project_config.scope_chdir == "global", "project switches must change the global cwd")
assert(project_config.silent_chdir == true, "project switches must not interrupt the command line")
assert(vim.tbl_contains(project_config.patterns, ".projx"), ".projx project marker is missing")

local function has_mapping(lhs)
	for _, map in ipairs(vim.api.nvim_get_keymap("n")) do
		if map.lhs == lhs then
			return true
		end
	end
	return false
end

assert(has_mapping(",fp"), "project picker mapping is missing")
assert(has_mapping(",fP"), "manual project registration mapping is missing")

local autocmds = vim.api.nvim_get_autocmds({ group = "NvimTreeProjectRootSync" })
assert(#autocmds == 1 and autocmds[1].event == "DirChanged", "nvim-tree project-root sync autocmd is missing")
