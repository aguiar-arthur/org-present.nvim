vim.api.nvim_create_user_command("OrgPresent", function(cmd)
  require("org-present").start({ titles = cmd.args ~= "" and cmd.args or nil })
end, {
  nargs = "?",
  complete = function()
    return { "large", "text" }
  end,
  desc = "Present this Org file as slides; `text` or `large` sets the titles",
})

vim.api.nvim_create_user_command("OrgPresentClearCache", function()
  require("org-present").clear_cache()
end, { desc = "Remove org-present's cached pictures of large titles" })

vim.api.nvim_create_user_command("OrgPresentTables", function(cmd)
  require("org-present").tables(cmd.args ~= "" and cmd.args or nil)
end, {
  nargs = "?",
  complete = function()
    return { "on", "off", "toggle" }
  end,
  desc = "Draw this Org buffer's tables as grids, but the one under the cursor",
})
