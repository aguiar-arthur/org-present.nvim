-- Runs a slide's code block, with a turning mark under it until it ends.

local draw = require("org-present.pure.draw")
local footer = require("org-present.pure.footer")
local outputs = require("org-present.screen.outputs")
local render = require("org-present.screen.render")
local run = require("org-present.machine.run")

local M = {}

-- Puts rows under a block, and draws them if its slide is the one shown.
local function show(state, index, key, rows)
  state.outputs[index] = state.outputs[index] or {}
  state.outputs[index][key] = rows
  if not state.closed and state.index == index then
    render.render(state, "keep")
  end
end

-- While a program runs, the end of what it printed shows above the mark: so
-- many rows, taken from so many bytes, however much it prints.
local LIVE_ROWS, LIVE_BYTES = 10, 8192

-- A turning mark under a block until its run ends, which `stop` ends.
-- Running it again, clearing it or saving the file drops the result of the
-- run before: only the token in `runs` is waited for.
---@param live { text: string } what the program has printed so far
---@return fun() stop
local function spin(state, index, key, slot, token, live)
  local timer, started, tick = vim.uv.new_timer(), vim.uv.hrtime(), 0
  local function stop()
    if not timer:is_closing() then
      timer:stop()
      timer:close()
    end
  end
  local function waiting()
    local seconds = math.floor((vim.uv.hrtime() - started) / 1e9)
    local rows = draw.latest(live.text, LIVE_ROWS)
    rows[#rows + 1] = { footer.running(tick, seconds), "OrgPresentTime" }
    return rows
  end
  show(state, index, key, waiting())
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
      local before, rows = #state.outputs[index][key], waiting()
      if #rows ~= before then
        -- The panel is taller now: the slide may be cut into pages elsewhere.
        show(state, index, key, rows)
        return
      end
      state.outputs[index][key] = rows
      local drawn = state.index == index
        and vim.iter(state.view.panels):find(function(p)
          return p.from == key
        end)
      if drawn then
        outputs.paint(state, drawn)
      end
    end)
  )
  return stop
end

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
  if not runner then
    show(state, index, key, { { ("No runner for %q"):format(panel.lang), "OrgPresentError" } })
    return
  end
  local slot, token = index .. ":" .. key, {}
  state.runs[slot] = token
  local live = { text = "" }
  local stop = spin(state, index, key, slot, token, live)
  local ctx = {
    dir = state.dir,
    lang = panel.lang,
    timeout = math.ceil(state.config.timeout * 1000),
  }
  run.exec(runner, code, ctx, function(result)
    stop()
    if state.runs[slot] == token then
      state.runs[slot] = nil
      show(state, index, key, draw.result(result))
    end
  end, function(data)
    live.text = (live.text .. data):sub(-LIVE_BYTES)
  end)
end

return M
