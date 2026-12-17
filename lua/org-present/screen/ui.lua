-- What surrounds a slide: the editor's own lines out of the way, the popup of
-- keys and the speaker notes.

local configure = require("org-present.pure.config")
local window = require("org-present.screen.window")

local M = {}

---@return fun() restore
function M.hide()
  local saved = {}
  for _, name in ipairs({ "laststatus", "showtabline", "cmdheight" }) do
    saved[name] = vim.o[name]
    vim.o[name] = 0
  end
  return function()
    for name, value in pairs(saved) do
      vim.o[name] = value
    end
  end
end

function M.notes_lines(slide)
  return #slide.notes > 0 and slide.notes or { "No notes on this slide." }
end

local function close_keys(close)
  local keys = {}
  for _, lhs in ipairs({ "q", "<Esc>", "?" }) do
    keys[lhs] = { close, desc = "Close" }
  end
  return keys
end

function M.help(state)
  local rows = {}
  for _, action in ipairs(configure.actions) do
    rows[#rows + 1] = ("  %-24s %s"):format(
      table.concat(state.config.keys[action[1]], " "),
      action[2]
    )
  end
  local width = 0
  for _, row in ipairs(rows) do
    width = math.max(width, vim.fn.strdisplaywidth(row) + 2)
  end
  window.open({
    width = width,
    height = #rows,
    title = " Keys ",
    zindex = (state.win.opts.zindex or 50) + 10,
    lines = rows,
    bo = { modifiable = false },
    keys = close_keys(function(win)
      win:close()
    end),
  })
end

function M.toggle_notes(state)
  if state.notes and state.notes:valid() then
    state.notes:close()
    state.notes = nil
    return
  end
  state.notes = window.open({
    width = vim.api.nvim_win_get_width(state.win.win) - 4,
    height = 6,
    row = vim.o.lines - 10 - state.config.margin,
    title = " Notes ",
    zindex = (state.win.opts.zindex or 50) + 5,
    enter = false,
    lines = M.notes_lines(state.slides[state.index]),
    bo = { modifiable = false },
    wo = { wrap = true },
  })
end

return M
