-- The cursor stays out of sight on a slide until the presenter moves it, and
-- is always there anywhere else: a popup, the command line, the file.

local M = {}

local HIDDEN = "a:OrgPresentHiddenCursor"

-- Only our own entry goes in and out of 'guicursor': other plugins edit it
-- too, and putting back a copy of it would put back what they had removed.
local function entries()
  return vim.split(vim.o.guicursor, ",", { trimempty = true })
end

local function hide()
  local list = entries()
  -- An empty 'guicursor' turns cursor styling off: leave it alone.
  if #list > 0 and not vim.list_contains(list, HIDDEN) then
    vim.o.guicursor = table.concat(vim.list_extend(list, { HIDDEN }), ",")
  end
end

function M.release()
  local list = entries()
  if vim.list_contains(list, HIDDEN) then
    list = vim.tbl_filter(function(entry)
      return entry ~= HIDDEN
    end, list)
    vim.o.guicursor = table.concat(list, ",")
  end
end

local function apply(state)
  if state.moved or vim.api.nvim_get_current_win() ~= state.win.win then
    M.release()
  else
    hide()
  end
end

M.apply = apply

---The deck has just put the cursor where a slide starts.
function M.rest(state)
  state.home = vim.api.nvim_win_get_cursor(state.win.win)
  state.moved = false
  apply(state)
end

---The presenter went somewhere, so show where.
function M.reveal(state)
  state.moved = true
  apply(state)
end

---@param group integer augroup that lives as long as the presentation
function M.watch(state, group)
  local buf = state.win.buf
  vim.api.nvim_create_autocmd("CursorMoved", {
    group = group,
    buffer = buf,
    callback = function()
      local at = vim.api.nvim_win_get_cursor(state.win.win)
      -- The rows of the other pages are hidden: the cursor stays on this one.
      local part = state.view.part
      if part and at[1] >= state.view.text and (at[1] < part.from or at[1] > part.to) then
        at = { at[1] < part.from and part.from or part.to, 0 }
        vim.api.nvim_win_set_cursor(state.win.win, at)
      end
      if not state.moved and not vim.deep_equal(at, state.home) then
        M.reveal(state)
      end
    end,
  })
  vim.api.nvim_create_autocmd({ "BufLeave", "CmdlineEnter" }, {
    group = group,
    callback = function(ev)
      if ev.event == "CmdlineEnter" or ev.buf == buf then
        M.release()
      end
    end,
  })
  vim.api.nvim_create_autocmd({ "BufEnter", "CmdlineLeave" }, {
    group = group,
    callback = function()
      apply(state)
    end,
  })
end

return M
