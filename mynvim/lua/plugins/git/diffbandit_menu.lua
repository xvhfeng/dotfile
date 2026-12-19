local M = {}

local descriptions = {
	branches = "浏览分支与分歧", buffers = "比较两个缓冲区", checkout = "切换分支",
	close = "关闭当前比较", commit = "打开提交面板", compare = "比较两个版本",
	current = "比较当前文件", diff = "比较两个文件", folder = "比较两个目录",
	["from-diff"] = "打开当前原生差异", git = "查看 Git 变化", help = "查看完整帮助",
	hunk = "操作当前差异块", log = "查看提交历史", menu = "打开 Git 工作流",
	merge = "解决合并冲突", native = "管理可选原生核心", ops = "查看 Jujutsu 操作历史",
	orig = "比较缓冲区与磁盘文件", pr = "查看 GitHub PR", rebase = "交互式变基",
	reflog = "查看 reflog", show = "查看指定提交", stashes = "查看 stash", undo = "撤销上次差异操作",
}

function M.open()
	if vim.fn.exists(":DiffBandit") ~= 2 then
		vim.notify("DiffBandit 尚未安装或加载", vim.log.levels.WARN)
		return
	end
	-- 通过插件自己的补全获取列表，新增子命令无需手动同步。
	local names = vim.fn.getcompletion("DiffBandit ", "cmdline")
	if #names == 0 then
		vim.notify("未能读取 DiffBandit 子命令", vim.log.levels.WARN)
		return
	end
	vim.ui.select(names, {
		prompt = "DiffBandit 子命令（选择后可补充参数，回车执行）",
		format_item = function(name)
			return name .. "  —  " .. (descriptions[name] or "DiffBandit 子命令")
		end,
	}, function(name)
		if not name then return end
		vim.schedule(function()
			-- 不自动执行，避免 checkout、discard 等有副作用的子命令被误触发。
			vim.api.nvim_feedkeys(":" .. "DiffBandit " .. name .. " ", "n", false)
		end)
	end)
end

return M
