-- The marks of one part of the slide, and the ways to put them.

local M = {}

local Canvas = {}
Canvas.__index = Canvas

---@param lines string[]
function M.of(lines)
  return setmetatable({ lines = lines, marks = {} }, Canvas)
end

-- `own` says the mark draws the row's own text, as against a border around it:
-- an editor shows the row as text, without these.
function Canvas:mark(i, col, opts, own)
  opts.priority = 150
  self.marks[#self.marks + 1] = { i, col, opts, own }
end

function Canvas:hide(i, col, last, own)
  if last > col then
    self:mark(i, col, { end_col = last, conceal = "" }, own)
  end
end

function Canvas:paint(i, hl)
  if #self.lines[i] > 0 then
    self:mark(i, 0, { end_col = #self.lines[i], hl_group = hl })
  end
end

return M
