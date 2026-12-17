-- What this machine and terminal can do with pictures, for everything that is
-- drawn as one: large titles, formulas and diagrams.

local M = {}

---@alias OrgPresentSnacksState
---| "ok" pictures can be shown
---| "missing" snacks.nvim is not installed
---| "no_image" it has no `image` module
---| "no_terminal" the terminal does not speak the kitty graphics protocol

-- Whether snacks.nvim can show pictures here, and when it cannot, why: the
-- one place that decides, for what is drawn and for what `:checkhealth` says.
---@param snacks? table the snacks.nvim module, nil when it is not installed
---@return OrgPresentSnacksState
function M.snacks_state(snacks)
  if not snacks then
    return "missing"
  end
  if type(snacks.image) ~= "table" or type(snacks.image.supports_terminal) ~= "function" then
    return "no_image"
  end
  return snacks.image.supports_terminal() and "ok" or "no_terminal"
end

---@return boolean whether pictures can be made (ImageMagick) and shown (snacks.nvim, in a terminal that speaks the kitty protocol)
function M.ready()
  if vim.fn.executable("magick") ~= 1 then
    return false
  end
  local ok, snacks = pcall(require, "snacks")
  return M.snacks_state(ok and snacks or nil) == "ok"
end

---@return { width: integer, height: integer, scale: number } a terminal cell, in pixels
function M.cell()
  local size = require("snacks").image.terminal.size()
  return { width = size.cell_width, height = size.cell_height, scale = size.scale or 1 }
end

return M
