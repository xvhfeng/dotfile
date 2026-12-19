local menu = require("plugins.git.menu")
assert(type(menu.open) == "function", "Git menu entry is missing")
local seen = {}
for _, item in ipairs(menu.actions) do
	assert(not seen[item.key], "duplicate Git mapping: " .. item.key)
	seen[item.key] = true
	assert(item.key:match("^<leader>g"), "Git mapping must use <leader>g")
	assert(type(item.run) == "function" and item.desc ~= "", "invalid Git action")
end
for _, key in ipairs({ "<leader>gg", "<leader>gs", "<leader>gbb", "<leader>gdb", "<leader>gmc" }) do
	assert(seen[key], "missing Git mapping: " .. key)
end
