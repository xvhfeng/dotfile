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
			require("lazy").load({ plugins = { "diffbandit.nvim" } })
			local result, err = require("diffbandit").git_compare(base, target, { root = root })
			if not result and err then vim.notify(tostring(err), vim.log.levels.ERROR) end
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
		if file then vim.cmd("DiffBandit merge " .. vim.fn.fnameescape(root .. "/" .. file)) end
	end)
end

local function checkout()
	choose_ref("选择要切换的本地分支", function(ref, root)
		vim.ui.select({ "取消", "切换到 " .. ref }, { prompt = "确认切换分支" }, function(choice)
			if choice and choice ~= "取消" then
				require("lazy").load({ plugins = { "diffbandit.nvim" } })
				require("diffbandit").git_checkout(ref, { root = root })
			end
		end)
	end, true)
end

local function add(key, desc, run)
	table.insert(M.actions, { key = "<leader>g" .. key, desc = desc, run = run })
end

add("s", "Git 状态（Neogit）", command("Neogit"))
add("cc", "创建提交", command("Neogit commit"))
add("ca", "提交选项（可选择 amend）", command("Neogit commit"))
add("cl", "查看提交历史", command("Flog"))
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
add("ll", "提交历史图", command("Flog"))
add("ls", "分屏查看提交历史图", command("Flogsplit"))
add("lc", "Flog Git 命令", command("Floggit"))
add("lg", "GV 提交历史", command("GV"))
add("lf", "当前文件历史", command("DiffviewFileHistory %"))
add("dd", "查看工作区差异", command("DiffBandit git"))
add("ds", "查看已暂存差异", command("DiffBandit git --staged"))
add("df", "查看当前文件差异", command("DiffBandit current"))
add("db", "比较两个分支或标签", compare)
add("dh", "DiffBandit 子命令菜单", function() require("plugins.git.diffbandit_menu").open() end)
add("dv", "打开 Diffview", command("DiffviewOpen"))
add("dc", "关闭 Diffview", command("DiffviewClose"))
add("mm", "合并分支", command("Neogit merge"))
add("mr", "变基分支", command("Neogit rebase"))
add("mc", "选择冲突文件并解决", conflict)
add("fb", "查看当前文件 blame", command("Git blame"))
add("fh", "查看当前文件历史", command("DiffviewFileHistory %"))
add("fd", "查看当前文件差异", command("DiffBandit current"))
add("fg", "搜索 Git 跟踪的文件", function()
	if not repository() then return end
	vim.ui.input({ prompt = "Git grep 搜索词：" }, function(pattern)
		if pattern and pattern ~= "" then
			vim.cmd("TigGrep " .. vim.fn.fnameescape(pattern))
		end
	end)
end)
add("xl", "打开 LazyGit", command("LazyGit"))
add("xc", "打开 LazyGit 配置", command("LazyGitConfig"))
add("xf", "LazyGit 当前文件历史", command("LazyGitCurrentFile"))
add("xb", "LazyGit 当前缓冲区过滤历史", command("LazyGitFilter"))
add("xt", "打开 Tig", command("Tig"))
add("xF", "Tig 查看当前文件", command("TigOpenCurrentFile"))
add("xp", "Tig 查看项目根目录", command("TigOpenProjectRootDir"))
add("xr", "恢复 Tig 上次搜索", command("TigGrepResume"))
add("xg", "Tig 搜索", command("TigGrep"))
add("xB", "Tig 查看 blame", command("TigBlame"))
add("xn", "打开 Neogit", command("Neogit"))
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
