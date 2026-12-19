return {
	core = {
		"CoreyKaylor/diffbandit.nvim",
		cmd = { "DiffBandit" },
		init = function()
			vim.api.nvim_create_autocmd("User", {
				group = vim.api.nvim_create_augroup("DiffBanditCommandMenu", { clear = true }),
				pattern = "DiffBanditSessionOpen",
				callback = function()
					vim.schedule(function()
						require("plugins.git.diffbandit_menu").open()
					end)
				end,
			})
		end,
		opts = {},
	},
}
