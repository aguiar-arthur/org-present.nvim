-- The cursor stays out of sight on a slide until the presenter moves it, and
-- is always there anywhere else: a popup, the command line, the file.

local M = {}

local HIDDEN = "a:OrgPresentHiddenCursor"
local saved

local function hide()
  -- An empty 'guicursor' turns cursor styling off: leave it alone.
  if not saved and vim.o.guicursor ~= "" then
    saved = vim.o.guicursor
    vim.o.guicursor = saved .. "," .. HIDDEN
  end
end

function M.release()
  if saved then
    vim.o.guicursor = saved
    saved = nil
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
