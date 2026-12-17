-- Sets the highlight groups of a presentation from the color scheme, and
-- again whenever it changes.

local colors = require("org-present.pure.colors")

local M = {}

---@param name string
---@param attr "fg"|"bg"
---@return integer?
local function color(name, attr)
  local hl = vim.api.nvim_get_hl(0, { name = name, link = false })
  return hl[attr]
end

---@param overrides table<string, vim.api.keyset.highlight>
function M.apply(overrides)
  for group, spec in pairs(colors.palette(color, vim.o.background == "dark")) do
    vim.api.nvim_set_hl(0, group, vim.tbl_extend("force", spec, { default = true }))
  end
  -- Not a color: the group that takes the cursor off a slide.
  vim.api.nvim_set_hl(0, "OrgPresentHiddenCursor", { blend = 100, nocombine = true })
  local named = {}
  for name, spec in pairs(overrides or {}) do
    named[colors.group(name)] = true
    vim.api.nvim_set_hl(0, colors.group(name), spec)
  end
  -- A large title takes the band's color, whoever set it.
  if not named.OrgPresentBigTitle then
    local band = vim.api.nvim_get_hl(0, { name = "OrgPresentTitle", link = false })
    local normal = vim.api.nvim_get_hl(0, { name = "OrgPresentNormal", link = false })
    vim.api.nvim_set_hl(0, "OrgPresentBigTitle", { fg = band.bg, bg = normal.bg })
  end
end

return M
