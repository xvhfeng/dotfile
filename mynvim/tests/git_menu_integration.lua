local menu = require("plugins.git.menu")
local function action(key)
	for _, item in ipairs(menu.actions) do
		if item.key == "<leader>g" .. key then return item.run end
	end
	error("missing Git action " .. key)
end

local original_dir = vim.fn.getcwd()
local root = vim.fn.tempname()
vim.fn.mkdir(root, "p")
local init = vim.system({ "git", "init", "-q", root }, { text = true }):wait()
assert(init.code == 0, init.stderr)
local commit = vim.system({ "git", "-C", root, "-c", "user.name=Test", "-c", "user.email=test@example.invalid", "commit", "-q", "--allow-empty", "-m", "test" }, { text = true }):wait()
assert(commit.code == 0, commit.stderr)
assert(vim.system({ "git", "-C", root, "branch", "topic" }):wait().code == 0)
vim.api.nvim_set_current_dir(root)

local selected = {}
local previous_select = vim.ui.select
vim.ui.select = function(items, _, callback)
	table.insert(selected, items)
	if #selected == 1 then callback("topic") else callback("取消") end
end
action("bb")()
assert(#selected == 2, "branch choice and confirmation were not shown")
assert(vim.tbl_contains(selected[1], "topic"), "local branch missing")
local branch = vim.system({ "git", "-C", root, "branch", "--show-current" }, { text = true }):wait()
assert(vim.trim(branch.stdout) ~= "topic", "cancelled checkout changed branch")

selected = {}
vim.ui.select = function(items, _, callback)
	table.insert(selected, items)
	callback(nil)
end
action("db")()
assert(vim.tbl_contains(selected[1], "topic"), "compare branch missing")
assert(vim.tbl_contains(selected[1], "输入提交 SHA 或版本表达式…"), "manual revision entry missing")
vim.ui.select = previous_select
vim.api.nvim_set_current_dir(original_dir)
