vim.api.nvim_create_user_command("OrgPresent", function()
  require("org-present").start()
end, { desc = "Present this Org file as slides" })
