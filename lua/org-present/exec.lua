-- Runs a slide's code block, with a turning mark under it until it ends.

local draw = require("org-present.draw")
local outputs = require("org-present.outputs")
local render = require("org-present.render")
local run = require("org-present.run")

local M = {}

---Runs the code block under the cursor.
function M.block(state)
  local row = vim.api.nvim_win_get_cursor(state.win.win)[1]
  local panel = outputs.panel_at(state, row)
  if not panel then
    vim.notify("No code block under the cursor", vim.log.levels.WARN)
    return
  end
  local index, key = state.index, panel.from
  local code =
    table.concat(vim.api.nvim_buf_get_lines(state.win.buf, panel.from, panel.to - 1, false), "\n")
  local runner = run.runners(state.config.runners)[panel.lang]
  local function show_rows(rows)
    state.outputs[index] = state.outputs[index] or {}
    state.outputs[index][key] = rows
    if not state.closed and state.index == index then
      render.render(state, "keep")
    end
  end
  if not runner then
    show_rows({ { ("No runner for %q"):format(panel.lang), "OrgPresentError" } })
    return
  end
  -- Running it again, clearing it or saving the file drops the result of
  -- the run before: only the token in `runs` is waited for.
  local slot, token = index .. ":" .. key, {}
  state.runs[slot] = token
  local timer, started, tick = vim.uv.new_timer(), vim.uv.hrtime(), 0
  local function stop()
    if not timer:is_closing() then
      timer:stop()
      timer:close()
    end
  end
  local function waiting()
    local seconds = math.floor((vim.uv.hrtime() - started) / 1e9)
    return { { draw.running(tick, seconds), "OrgPresentTime" } }
  end
  show_rows(waiting())
  timer:start(
    100,
    100,
    vim.schedule_wrap(function()
      if timer:is_closing() then
        return
      end
      if state.runs[slot] ~= token or state.closed then
        stop()
        return
      end
      tick = tick + 1
      state.outputs[index][key] = waiting()
      local drawn = state.index == index
        and vim.iter(state.panels):find(function(p)
          return p.from == key
        end)
      if drawn then
        outputs.paint(state, drawn)
      end
    end)
  )
  run.exec(runner, code, { dir = state.dir, lang = panel.lang }, function(result)
    stop()
    if state.runs[slot] == token then
      state.runs[slot] = nil
      show_rows(run.lines(result))
    end
  end)
end

return M
