local root = vim.fn.getcwd()
vim.opt.rtp:prepend(root)
for _, dep in ipairs({ "orgmode", "dracula.nvim" }) do
  vim.opt.rtp:prepend(root .. "/.demo/" .. dep)
end
vim.o.termguicolors = true
vim.o.laststatus = 3
vim.o.showmode = false
vim.o.swapfile = false
vim.o.hlsearch = false
vim.cmd.colorscheme("dracula")
require("orgmode").setup({})
require("org-present").setup({ width = 96 })
vim.cmd.runtime("plugin/org-present.lua")
