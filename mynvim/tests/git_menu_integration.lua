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
vim.fn.writefile({ "hello git search" }, root .. "/file with space.txt")
assert(vim.system({ "git", "-C", root, "add", "--", "file with space.txt" }):wait().code == 0)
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
local previous_input = vim.ui.input
vim.ui.input = function(_, callback) callback("git search") end
action("fg")()
local qf = vim.fn.getqflist()
assert(#qf == 1 and qf[1].lnum == 1 and qf[1].text == "hello git search", "Git grep quickfix result is incorrect")
assert(vim.api.nvim_buf_get_name(qf[1].bufnr):match("file with space%.txt$"), "Git grep path is incorrect")
vim.ui.input = previous_input
vim.cmd("cclose")
local file_commit = vim.system({ "git", "-C", root, "-c", "user.name=Test", "-c", "user.email=test@example.invalid", "commit", "-q", "-m", "tracked file" }, { text = true }):wait()
assert(file_commit.code == 0, file_commit.stderr)
vim.cmd.edit(vim.fn.fnameescape(root .. "/file with space.txt"))
action("fh")()
local found_history = false
for view in pairs(require("diffbandit.state").views) do
	if view.view_kind == "log" and view.opts.pathspecs and view.opts.pathspecs[1] == "file with space.txt" then
		found_history = true
	end
end
assert(found_history, "file history did not open with the current file path")
vim.api.nvim_set_current_dir(original_dir)
