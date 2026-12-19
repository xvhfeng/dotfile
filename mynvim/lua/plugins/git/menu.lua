local M = { core = { only_keymapping = true }, actions = {} }

local function repository()
	local result = vim.system({ "git", "rev-parse", "--show-toplevel" }, { text = true }):wait()
	if result.code ~= 0 then
		vim.notify("当前目录不在 Git 仓库中", vim.log.levels.WARN)
		return nil
	end
	return vim.trim(result.stdout)
end

local function command(cmd)
	return function()
		if repository() then vim.cmd(cmd) end
	end
end

local function choose_ref(title, callback, local_only)
	local root = repository()
	if not root then return end
	local args = { "git", "-C", root, "for-each-ref", "--format=%(refname:short)", "refs/heads" }
	if not local_only then vim.list_extend(args, { "refs/remotes", "refs/tags" }) end
	local result = vim.system(args, { text = true }):wait()
	if result.code ~= 0 then
		vim.notify("无法读取 Git 版本：" .. (result.stderr or ""), vim.log.levels.ERROR)
		return
	end
	local refs = vim.split(vim.trim(result.stdout), "\n", { trimempty = true })
	if not local_only then table.insert(refs, 1, "输入提交 SHA 或版本表达式…") end
	if #refs == 0 then vim.notify("没有可选择的本地分支", vim.log.levels.WARN); return end
	vim.ui.select(refs, { prompt = title }, function(ref)
		if ref == "输入提交 SHA 或版本表达式…" then
			vim.ui.input({ prompt = "Git 版本：" }, function(value)
				if value and value ~= "" then callback(value, root) end
			end)
		elseif ref then callback(ref, root) end
	end)
end

local function compare()
	choose_ref("选择基准分支或标签", function(base, root)
		choose_ref("选择目标分支或标签", function(target)
			for _, ref in ipairs({ base, target }) do
				local result = vim.system({ "git", "-C", root, "rev-parse", "--verify", "--end-of-options", ref .. "^{commit}" }, { text = true }):wait()
				if result.code ~= 0 then
					vim.notify("无效的 Git 版本：" .. ref, vim.log.levels.ERROR)
					return
				end
			end
			vim.cmd("DiffviewOpen " .. vim.fn.fnameescape(base .. ".." .. target) .. " -C" .. vim.fn.fnameescape(root))
		end)
	end)
end

local function conflict()
	local root = repository()
	if not root then return end
	local result = vim.system({ "git", "-C", root, "diff", "--name-only", "--diff-filter=U", "-z" }, { text = false }):wait()
	if result.code ~= 0 then
		vim.notify("无法读取冲突文件", vim.log.levels.ERROR)
		return
	end
	local files = vim.split(result.stdout or "", "\0", { plain = true, trimempty = true })
	if #files == 0 then vim.notify("当前仓库没有未解决的冲突"); return end
	vim.ui.select(files, { prompt = "选择冲突文件" }, function(file)
		if file then vim.cmd("DiffviewOpen -C" .. vim.fn.fnameescape(root) .. " -- " .. vim.fn.fnameescape(root .. "/" .. file)) end
	end)
end

local function checkout()
	choose_ref("选择要切换的本地分支", function(ref, root)
		vim.ui.select({ "取消", "切换到 " .. ref }, { prompt = "确认切换分支" }, function(choice)
			if choice and choice ~= "取消" then
				local result = vim.system({ "git", "-C", root, "switch", "--", ref }, { text = true }):wait()
				if result.code ~= 0 then
					vim.notify("切换分支失败：" .. (result.stderr or ""), vim.log.levels.ERROR)
				else
					vim.notify("已切换分支：" .. ref)
				end
			end
		end)
	end, true)
end

local function file_history()
	local root = repository()
	if not root then return end
	local filename = vim.api.nvim_buf_get_name(0)
	local relative = vim.fs.relpath(root, filename)
	if not relative or relative == "" then
		vim.notify("当前缓冲区不是该 Git 仓库中的文件", vim.log.levels.WARN)
		return
	end
	vim.cmd("DiffviewFileHistory -C" .. vim.fn.fnameescape(root) .. " " .. vim.fn.fnameescape(filename))
end

local function file_diff()
	local root = repository()
	if not root then return end
	local filename = vim.api.nvim_buf_get_name(0)
	if not vim.fs.relpath(root, filename) then
		vim.notify("当前缓冲区不是该 Git 仓库中的文件", vim.log.levels.WARN)
		return
	end
	vim.cmd("DiffviewOpen -C" .. vim.fn.fnameescape(root) .. " -- " .. vim.fn.fnameescape(filename))
end

local function git_grep()
	local root = repository()
	if not root then return end
	vim.ui.input({ prompt = "Git grep 搜索词：" }, function(pattern)
		if not pattern or pattern == "" then return end
		local result = vim.system({ "git", "-C", root, "grep", "-n", "-z", "-F", "--", pattern }, { text = false }):wait()
		if result.code == 1 then vim.notify("没有找到匹配结果"); return end
		if result.code ~= 0 then vim.notify("Git 搜索失败：" .. (result.stderr or ""), vim.log.levels.ERROR); return end
		local items = {}
		for filename, line, text in (result.stdout or ""):gmatch("([^%z]+)%z(%d+)%z([^\n]*)\n") do
			table.insert(items, { filename = vim.fs.joinpath(root, filename), lnum = tonumber(line), text = text })
		end
		vim.fn.setqflist({}, " ", { title = "Git grep: " .. pattern, items = items })
		vim.cmd("copen")
	end)
end

local function add(key, desc, run)
	table.insert(M.actions, { key = "<leader>g" .. key, desc = desc, run = run })
end

add("s", "Git 状态（Neogit）", command("Neogit"))
add("cc", "创建提交", command("Neogit commit"))
add("ca", "提交选项（可选择 amend）", command("Neogit commit"))
add("cl", "查看提交历史", command("DiffviewFileHistory"))
add("bb", "选择并切换分支", checkout)
add("bc", "创建分支", command("Neogit branch"))
add("bm", "合并分支", command("Neogit merge"))
add("br", "变基分支", command("Neogit rebase"))
add("rf", "获取远端更新", command("Neogit fetch"))
add("rl", "拉取远端更新", command("Neogit pull"))
add("rp", "推送到远端", command("Neogit push"))
add("ts", "查看暂存与工作区", command("Neogit"))
add("tp", "保存或管理 stash", command("Neogit stash"))
add("tl", "查看并应用 stash", command("Neogit stash"))
add("ll", "查看提交历史", command("DiffviewFileHistory"))
add("lf", "当前文件历史", file_history)
add("dd", "查看工作区差异", command("DiffviewOpen"))
add("ds", "查看已暂存差异", command("DiffviewOpen --cached"))
add("df", "查看当前文件差异", file_diff)
add("db", "比较两个分支或标签", compare)
add("dh", "Diffview 命令菜单", function() require("plugins.git.diffview_menu").open() end)
add("dc", "关闭 Diffview", command("DiffviewClose"))
add("mm", "合并分支", command("Neogit merge"))
add("mr", "变基分支", command("Neogit rebase"))
add("mc", "选择冲突文件并解决", conflict)
add("fb", "查看当前文件 blame", command("Git blame"))
add("fh", "查看当前文件历史", file_history)
add("fd", "查看当前文件差异", file_diff)
add("fg", "搜索 Git 跟踪的文件", git_grep)
add(":", "输入 Git 命令", function()
	if repository() then vim.api.nvim_feedkeys(":Git ", "n", false) end
end)

function M.open()
	if not repository() then return end
	local pickers = require("telescope.pickers")
	local finders = require("telescope.finders")
	local actions = require("telescope.actions")
	local state = require("telescope.actions.state")
	pickers.new({}, {
		prompt_title = "Git 操作",
		finder = finders.new_table({ results = M.actions, entry_maker = function(item)
			return { value = item, display = item.desc .. "  " .. item.key, ordinal = item.desc .. " " .. item.key }
		end }),
		sorter = require("telescope.config").values.generic_sorter({}),
		attach_mappings = function(buf)
			actions.select_default:replace(function()
				local entry = state.get_selected_entry()
				actions.close(buf)
				if entry then entry.value.run() end
			end)
			return true
		end,
	}):find()
end

add("g", "Git 操作菜单", M.open)
M.mapping = { keymaps = {} }
for _, item in ipairs(M.actions) do
	table.insert(M.mapping.keymaps, { mode = "n", key = item.key, action = item.run, desc = item.desc })
end

return M
