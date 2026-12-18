-- What each key does while presenting.

local configure = require("org-present.pure.config")
local cursor = require("org-present.screen.cursor")
local exec = require("org-present.presentation.exec")
local prefetch = require("org-present.screen.prefetch")
local render = require("org-present.screen.render")
local titles = require("org-present.screen.titles")
local ui = require("org-present.screen.ui")

local M = {}

local function jump(state, forward)
  local stops = state.view.stops
  if #stops == 0 then
    return
  end
  local win = state.win.win
  -- A cursor the presenter has not moved is at the slide's start, wherever
  -- the window has been scrolled to.
  local row = state.moved and vim.api.nvim_win_get_cursor(win)[1] or state.view.first
  local target
  for k = forward and 1 or #stops, forward and #stops or 1, forward and 1 or -1 do
    local stop = stops[k]
    if forward and stop.row > row or not forward and stop.last < row then
      target = stop
      break
    end
  end
  target = target or stops[forward and 1 or #stops]
  vim.api.nvim_win_set_cursor(win, { target.row, 0 })
  cursor.reveal(state)
  vim.api.nvim_win_call(win, function()
    if target.last > vim.fn.line("w$") then
      vim.cmd("normal! zt")
    end
  end)
end

local function by_name(state)
  local go = function(index, step, part)
    render.go(state, index, step, part)
  end
  return {
    -- The pages of a step come first, then its next step, whose new rows are
    -- at the end: on its last page.
    next = function()
      if state.part < #state.view.parts then
        go(state.index, state.step, state.part + 1)
      elseif state.step < #state.slides[state.index].steps then
        go(state.index, state.step + 1, "last")
      elseif state.index < #state.slides then
        go(state.index + 1)
      end
    end,
    prev = function()
      if state.part > 1 then
        go(state.index, state.step, state.part - 1)
      elseif state.step > 1 then
        go(state.index, state.step - 1, "last")
      elseif state.index > 1 then
        go(state.index - 1, "last", "last")
      end
    end,
    first = function()
      go(vim.v.count > 0 and vim.v.count or 1)
    end,
    last = function()
      go(vim.v.count > 0 and vim.v.count or #state.slides)
    end,
    next_block = function()
      jump(state, true)
    end,
    prev_block = function()
      jump(state, false)
    end,
    overview = function()
      cursor.release()
      vim.ui.select(state.slides, {
        prompt = "Slides",
        format_item = function(slide)
          return slide.title
        end,
      }, function(_, index)
        if index then
          go(index)
        elseif not state.closed then
          cursor.apply(state)
        end
      end)
    end,
    notes = function()
      ui.toggle_notes(state)
    end,
    titles = function()
      state.titles = state.titles == "large" and "text" or "large"
      if state.titles == "large" and not titles.pen(state) then
        state.titles = "text"
        vim.notify(
          "Large titles need snacks.nvim, ImageMagick, a font and a terminal that shows pictures",
          vim.log.levels.WARN
        )
        return
      end
      render.render(state)
      prefetch.start(state)
    end,
    run = function()
      exec.block(state)
    end,
    clear = function()
      state.outputs[state.index] = nil
      state.runs = {}
      render.render(state, "keep")
    end,
    edit = function(win)
      local slide = state.slides[state.index]
      win:close()
      vim.api.nvim_set_current_win(state.source)
      vim.api.nvim_win_set_cursor(state.source, { slide.row, 0 })
      vim.cmd("normal! zvzz")
    end,
    help = function()
      ui.help(state)
    end,
    quit = function(win)
      win:close()
    end,
  }
end

---@return table<string, { [1]: fun(win: OrgPresentWindow), desc: string }> by key
function M.keys(state)
  local actions, keys = by_name(state), {}
  for _, action in ipairs(configure.actions) do
    for _, lhs in ipairs(state.config.keys[action[1]]) do
      keys[lhs] = { actions[action[1]], desc = action[2] }
    end
  end
  return keys
end

return M
