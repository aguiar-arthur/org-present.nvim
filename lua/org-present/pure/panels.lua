-- Blocks drawn on the slide: quotes, centered text and the panel code sits on.

local cells_of = require("org-present.pure.cells")
local draw = require("org-present.pure.draw")
local inline = require("org-present.pure.inline")
local markup = require("org-present.pure.markup")

local cells, pad, cut = cells_of.cells, cells_of.pad, cells_of.cut

local M = {}

function M.quote(canvas, from, to)
  for k = from, to do
    canvas:mark(k, 0, { virt_text = { { "▌ ", "OrgPresentQuote" } }, virt_text_pos = "inline" })
    if k == from or k == to then
      canvas:hide(k, 0, #canvas.lines[k])
    else
      canvas:paint(k, "OrgPresentQuoteText")
      inline.markup(canvas, k)
    end
  end
end

-- A block's lines in the middle of the slide, its fences gone with no empty
-- row left behind.
function M.center(canvas, from, to, width)
  for _, row in ipairs({ from, to }) do
    canvas:mark(row, 0, { conceal_lines = "" })
  end
  for k = from + 1, to - 1 do
    local line = markup.plain(markup.pretty(canvas.lines[k]))
    local left = draw.indent(cells(line), width)
    if left > 0 then
      canvas:mark(k, 0, { virt_text = { { pad(left) } }, virt_text_pos = "inline" })
    end
    inline.markup(canvas, k)
  end
end

-- The right edge of a panel: its shadow, after a fill of its color.
local function edge(fill)
  return { { fill, "OrgPresentCode" }, { "▌", "OrgPresentShadow" } }
end

-- A block's rows on a panel with a shadow, its language on the first. It is
-- as wide as its longest row, within the slide, and no narrower than `least`.
function M.panel(canvas, from, to, label, width, least, lit)
  local lines = canvas.lines
  local widest = 0
  for k = from + 1, to - 1 do
    widest = math.max(widest, cells(lines[k]))
  end
  local w = math.min(width - 1, math.max(widest + 4, cells(label) + 6, 24, least or 0))
  canvas:hide(from, 0, #lines[from])
  local top = label == "" and {} or { { " " .. label .. " ", "OrgPresentLabel" } }
  top[#top + 1] = { pad(w - (label == "" and 0 or cells(label) + 2)), "OrgPresentCode" }
  -- Under the language's name, a row of panel before the code starts.
  local gap = label ~= "" and { edge(pad(w)) }
  canvas:mark(from, 0, { virt_text = top, virt_text_pos = "inline", virt_lines = gap or nil })
  for k = from + 1, to - 1 do
    local line, fill = lines[k], pad(w - 2 - cells(lines[k]))
    if cells(line) > w - 2 then
      canvas:hide(k, cut(line, w - 3), #line)
      fill = "…"
    end
    canvas:paint(k, "OrgPresentCode")
    if lit and not lit[k - from] then
      canvas:paint(k, "OrgPresentDim")
    end
    canvas:mark(k, 0, { virt_text = { { "  ", "OrgPresentCode" } }, virt_text_pos = "inline" })
    canvas:mark(k, #line, { virt_text = edge(fill), virt_text_pos = "inline" })
  end
  canvas:hide(to, 0, #lines[to])
  canvas:mark(to, 0, {
    virt_text = edge(pad(w)),
    virt_text_pos = "inline",
    virt_lines = { { { " " }, { string.rep("▀", w - 1) .. "▘", "OrgPresentShadow" } } },
  })
  return { from = from, to = to, w = w, lang = label }
end

return M
