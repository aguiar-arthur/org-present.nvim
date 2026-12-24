-- The bar under a slide, and the clock and the spinner of a running block.

local cells = require("org-present.pure.cells").cells

local M = {}

function M.clock(seconds)
  local h, m, s = math.floor(seconds / 3600), math.floor(seconds / 60) % 60, seconds % 60
  return h > 0 and ("%d:%02d:%02d"):format(h, m, s) or ("%02d:%02d"):format(m, s)
end

---@param o { index: integer, total: integer, step: integer, steps: integer, elapsed: integer, duration?: integer, width: integer, notes?: boolean, pending?: integer, more?: string, part?: integer, parts?: integer }
function M.footer(o)
  local right = {}
  if o.pending and o.pending > 0 then
    right[#right + 1] = { (" ◌ %d "):format(o.pending), "OrgPresentTime" }
  end
  if o.more then
    right[#right + 1] = { " " .. o.more .. " ", "OrgPresentMore" }
  end
  if o.notes then
    right[#right + 1] = { " ✎ ", "OrgPresentTime" }
  end
  if o.parts and o.parts > 1 then
    right[#right + 1] = { (" ▤  %d/%d  "):format(o.part, o.parts), "OrgPresentStep" }
  end
  if o.steps > 1 then
    local marks = {}
    for k = 1, o.steps do
      marks[k] = k <= o.step and "●" or "○"
    end
    local dots = table.concat(marks, " ")
    right[#right + 1] = { " " .. dots .. " ", "OrgPresentStep" }
  end
  right[#right + 1] = { (" %d / %d "):format(o.index, o.total), "OrgPresentCount" }
  local progress = (o.index - 1 + o.step / o.steps) / o.total
  local left = { " " .. M.clock(o.elapsed) .. " ", "OrgPresentTime" }
  if o.duration then
    -- Late: the time is up, or more of it has gone than of the talk.
    local late = o.elapsed > o.duration or o.elapsed / o.duration > progress + 0.1
    left = {
      (" %s / %s "):format(M.clock(o.elapsed), M.clock(o.duration)),
      late and "OrgPresentMore" or "OrgPresentTime",
    }
  end
  local used = cells(left[1])
  for _, chunk in ipairs(right) do
    used = used + cells(chunk[1])
  end
  local bar = math.max(0, o.width - 4 - used)
  local done = math.floor(bar * progress + 0.5)
  local out = {
    left,
    { " " .. string.rep("━", done), "OrgPresentDone" },
    { string.rep("─", bar - done) .. " ", "OrgPresentLeft" },
  }
  return vim.list_extend(out, right)
end

local frames = { "⠋", "⠙", "⠹", "⠸", "⠼", "⠴", "⠦", "⠧", "⠇", "⠏" }

---@param tick integer
---@param seconds integer since the program started
---@return string what a block shows while it runs
function M.running(tick, seconds)
  local text = frames[tick % #frames + 1] .. " running"
  return seconds > 0 and ("%s %ds"):format(text, seconds) or text
end

return M
