-- What is drawn under a code block: what its program printed, and what
-- another plugin wrote there, restyled to sit in the panel.

local draw = require("org-present.pure.draw")

local M = {}

local ns = vim.api.nvim_create_namespace("org_present")

local function namespaces(state)
  return vim.tbl_map(vim.api.nvim_create_namespace, state.config.output.namespaces)
end

function M.panel_at(state, row)
  return vim.iter(state.view.panels):find(function(p)
    return p.from <= row and row <= p.to
  end)
end

function M.paint(state, panel)
  local rows = (state.outputs[state.index] or {})[panel.from]
  if not rows or panel.to - panel.from <= 1 then
    return
  end
  state.view.marks[panel.from] = vim.api.nvim_buf_set_extmark(state.win.buf, ns, panel.to - 2, 0, {
    id = state.view.marks[panel.from],
    virt_lines = draw.output(
      vim.tbl_map(function(row)
        return { row }
      end, rows),
      panel.w
    ),
    priority = 150,
  })
end

local function restyle(state)
  local buf = state.win.buf
  if not vim.api.nvim_buf_is_valid(buf) then
    return
  end
  for _, id in ipairs(namespaces(state)) do
    for _, mark in ipairs(vim.api.nvim_buf_get_extmarks(buf, id, 0, -1, { details = true })) do
      local key, details = id .. ":" .. mark[1], mark[4]
      local panel = M.panel_at(state, mark[2] + 1)
      if panel and details.virt_lines and not state.view.styled[key] then
        state.view.styled[key] = true
        vim.api.nvim_buf_set_extmark(buf, id, mark[2], mark[3], {
          id = mark[1],
          priority = details.priority,
          virt_lines = draw.output(details.virt_lines, panel.w),
        })
      end
    end
  end
end

---Restyles other plugins' output as it appears on this presentation's slide.
function M.watch(state)
  vim.api.nvim_set_decoration_provider(ns, {
    on_win = function(_, _, buf)
      if state.closed or buf ~= state.win.buf then
        return
      end
      for _, id in ipairs(namespaces(state)) do
        for _, mark in ipairs(vim.api.nvim_buf_get_extmarks(buf, id, 0, -1, {})) do
          if not state.view.styled[id .. ":" .. mark[1]] then
            vim.schedule(function()
              restyle(state)
            end)
            return
          end
        end
      end
    end,
  })
end

---Clears what other plugins drew under the blocks.
function M.clean(state, buf)
  for _, id in ipairs(namespaces(state)) do
    vim.api.nvim_buf_clear_namespace(buf, id, 0, -1)
  end
end

return M
