-- Tables drawn as grids in an Org buffer being edited, as they are on a slide.
-- The table the cursor is in stays text, to be edited and aligned; the others
-- are drawn over theirs, which is hidden. Nothing in the buffer changes.

local blocks = require("org-present.pure.blocks")
local decorate = require("org-present.pure.decorate")
local highlights = require("org-present.screen.highlights")

local M = {}

local ns = vim.api.nvim_create_namespace("org_present_tables")

---@class OrgPresentTablesState
---@field at integer|false the first row of the table the cursor is in, drawn as text
---@field width integer columns the grids were made for
---@field ranges { from: integer, to: integer }[] where the tables were

---@type table<integer, OrgPresentTablesState>
local attached = {}

local function window_of(buf)
  local win = vim.api.nvim_get_current_win()
  if vim.api.nvim_win_get_buf(win) == buf then
    return win
  end
  return vim.fn.win_findbuf(buf)[1]
end

local function table_at(ranges, row)
  for _, range in ipairs(ranges) do
    if row >= range.from and row <= range.to then
      return range.from
    end
  end
  return false
end

---Draws the tables of a buffer again.
---@param force? boolean the text changed, so find the tables again
function M.refresh(buf, force)
  local state = attached[buf]
  local win = state and vim.api.nvim_buf_is_valid(buf) and window_of(buf)
  if not win then
    return
  end
  local width = vim.api.nvim_win_get_width(win) - vim.fn.getwininfo(win)[1].textoff - 1
  local row = vim.api.nvim_win_get_cursor(win)[1]
  local at = table_at(state.ranges, row)
  if not force and state.at == at and state.width == width then
    return
  end
  -- Hidden text needs 'conceallevel' 2, which an Org window may not have.
  if vim.wo[win].conceallevel < 2 then
    vim.wo[win].conceallevel = 2
  end
  local lines = vim.api.nvim_buf_get_lines(buf, 0, -1, false)
  local tables = decorate.tables(lines, width, blocks.regions(lines))
  state.ranges = vim.tbl_map(function(t)
    return { from = t.from, to = t.to }
  end, tables)
  state.at, state.width = table_at(state.ranges, row), width
  vim.api.nvim_buf_clear_namespace(buf, ns, 0, -1)
  for _, t in ipairs(tables) do
    if t.from ~= state.at then
      for _, mark in ipairs(t.marks) do
        vim.api.nvim_buf_set_extmark(buf, ns, mark[1] - 1, mark[2], mark[3])
      end
    end
  end
end

-- A window made narrower or wider has other grids to fit.
local function watch_size(group)
  vim.api.nvim_create_autocmd({ "VimResized", "WinResized" }, {
    group = group,
    callback = function()
      for buf in pairs(attached) do
        M.refresh(buf, true)
      end
    end,
  })
end

---@param buf? integer
---@param overrides? table<string, vim.api.keyset.highlight> the `highlights` option
function M.attach(buf, overrides)
  buf = buf or vim.api.nvim_get_current_buf()
  if attached[buf] then
    return
  end
  highlights.apply(overrides)
  local fresh = next(attached) == nil
  local group = vim.api.nvim_create_augroup("org_present_tables", { clear = false })
  if fresh then
    watch_size(group)
  end
  attached[buf] = { at = false, width = 0, ranges = {} }
  vim.api.nvim_create_autocmd({ "TextChanged", "TextChangedI", "TextChangedP", "BufWinEnter" }, {
    group = group,
    buffer = buf,
    callback = function()
      M.refresh(buf, true)
    end,
  })
  vim.api.nvim_create_autocmd({ "CursorMoved", "CursorMovedI", "WinEnter" }, {
    group = group,
    buffer = buf,
    callback = function()
      M.refresh(buf)
    end,
  })
  vim.api.nvim_create_autocmd("BufWipeout", {
    group = group,
    buffer = buf,
    callback = function()
      attached[buf] = nil
    end,
  })
  M.refresh(buf, true)
end

---@param buf? integer
function M.detach(buf)
  buf = buf or vim.api.nvim_get_current_buf()
  if not attached[buf] then
    return
  end
  attached[buf] = nil
  vim.api.nvim_clear_autocmds({ group = "org_present_tables", buffer = buf })
  vim.api.nvim_buf_clear_namespace(buf, ns, 0, -1)
  if next(attached) == nil then
    vim.api.nvim_clear_autocmds({ group = "org_present_tables" })
  end
end

---@param buf? integer
---@return boolean
function M.is_attached(buf)
  return attached[buf or vim.api.nvim_get_current_buf()] ~= nil
end

return M
