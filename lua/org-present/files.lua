-- Reading files from disk, for what a deck includes.

local M = {}

-- The lines of a file, or nil when it cannot be read.
---@param path string
---@return string[]?
function M.lines(path)
  local ok, lines = pcall(vim.fn.readfile, path)
  return ok and lines or nil
end

return M
