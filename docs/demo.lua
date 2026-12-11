local root = vim.fn.getcwd()
vim.opt.rtp:prepend(root)
for _, dep in ipairs({ "orgmode", "dracula.nvim", "snacks.nvim" }) do
  if vim.uv.fs_stat(root .. "/.demo/" .. dep) then
    vim.opt.rtp:prepend(root .. "/.demo/" .. dep)
  end
end
vim.o.termguicolors = true
vim.o.laststatus = 3
vim.o.showmode = false
vim.o.swapfile = false
vim.o.hlsearch = false
vim.cmd.colorscheme("dracula")
require("orgmode").setup({})
if pcall(require, "snacks") then
  require("snacks").setup({ image = { enabled = true }, picker = { enabled = true } })
end
require("org-present").setup({ width = 96 })
vim.cmd.runtime("plugin/org-present.lua")
