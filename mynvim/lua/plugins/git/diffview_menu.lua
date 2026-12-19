local M = {}

local descriptions = {
	DiffviewOpen = "打开工作区或指定版本的差异，可输入版本与路径",
	DiffviewFileHistory = "查看项目或指定文件的提交历史，可输入路径与选项",
	DiffviewClose = "关闭当前差异视图",
	DiffviewFocusFiles = "聚焦文件列表",
	DiffviewToggleFiles = "显示或隐藏文件列表",
	DiffviewRefresh = "刷新文件列表和状态",
	DiffviewLog = "查看 Diffview 调试日志",
}

function M.open()
	local commands = vim.fn.getcompletion("Diffview", "command")
	if #commands == 0 then
		vim.notify("未找到 Diffview 命令", vim.log.levels.WARN)
		return
	end
	vim.ui.select(commands, {
		prompt = "Diffview 命令（选择后可输入参数，回车执行）",
		format_item = function(name)
			return name .. "  —  " .. (descriptions[name] or "Diffview 命令")
		end,
	}, function(name)
		if not name then return end
		vim.schedule(function()
			vim.api.nvim_feedkeys(":" .. name .. " ", "n", false)
		end)
	end)
end

return M
