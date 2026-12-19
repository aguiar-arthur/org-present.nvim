-- How a slide's text is dressed, with virtual text and highlights: blocks,
-- quotes, headings, lists, tables and emphasis, one function each. This only
-- plans it, row by row; extmarks.lua puts the plan in a buffer.

local blocks = require("org-present.pure.blocks")
local draw = require("org-present.pure.draw")
local markup = require("org-present.pure.markup")
local paging = require("org-present.pure.paging")
local slides = require("org-present.pure.slides")

local M = {}

local cells, pad = draw.cells, draw.pad

local glyphs = { "◆", "◇", "•" }
local boxes = { [" "] = { "☐", "OrgPresentUncheck" }, ["-"] = { "◐", "OrgPresentUncheck" } }
boxes.x = { "✔", "OrgPresentCheck" }
boxes.X = boxes.x

-- The marks of one part of the slide, in the order they are put. Rows count
-- from 1, as in `lines`.
local Canvas = {}
Canvas.__index = Canvas

---@param lines string[]
local function canvas_of(lines)
  return setmetatable({ lines = lines, marks = {} }, Canvas)
end

function Canvas:mark(i, col, opts)
  opts.priority = 150
  self.marks[#self.marks + 1] = { i, col, opts }
end

function Canvas:hide(i, col, last)
  if last > col then
    self:mark(i, col, { end_col = last, conceal = "" })
  end
end

function Canvas:paint(i, hl)
  if #self.lines[i] > 0 then
    self:mark(i, 0, { end_col = #self.lines[i], hl_group = hl })
  end
end

-- The part of a link that does not show: its target and brackets.
local function hidden_in(links, pos)
  for _, link in ipairs(links) do
    if pos >= link.first and pos <= link.last and (pos < link.shown or pos > link.shown_last) then
      return true
    end
  end
  return false
end

local function links(canvas, i)
  for _, link in ipairs(markup.links(canvas.lines[i])) do
    canvas:hide(i, link.first - 1, link.shown - 1)
    canvas:hide(i, link.shown_last, link.last)
    canvas:mark(i, link.shown - 1, { end_col = link.shown_last, hl_group = "OrgPresentLink" })
  end
end

-- Entities and scripts, drawn as the symbols they stand for. Code and verbatim
-- text is left as it was written.
local function symbols(canvas, i)
  local line = canvas.lines[i]
  local skip = markup.links(line)
  for _, span in ipairs(markup.spans(line)) do
    if span.kind == "code" or span.kind == "verbatim" then
      skip[#skip + 1] =
        { first = span.first, last = span.last, shown = span.last + 1, shown_last = 0 }
    end
  end
  for _, symbol in ipairs(markup.symbols(line)) do
    if not (hidden_in(skip, symbol.first) or hidden_in(skip, symbol.last)) then
      canvas:hide(i, symbol.first - 1, symbol.last)
      if symbol.text ~= "" then
        canvas:mark(i, symbol.first - 1, {
          virt_text = { { symbol.text } },
          virt_text_pos = "inline",
        })
      end
    end
  end
end

local function emphasis(canvas, i)
  local hidden = markup.links(canvas.lines[i])
  for _, span in ipairs(markup.spans(canvas.lines[i])) do
    if not (hidden_in(hidden, span.first) or hidden_in(hidden, span.last)) then
      canvas:hide(i, span.first - 1, span.first)
      canvas:hide(i, span.last - 1, span.last)
      canvas:mark(i, span.first, { end_col = span.last - 1, hl_group = "@org." .. span.kind })
    end
  end
end

-- What a row of text shows in place of its markup: emphasis, links and symbols.
local function inline_markup(canvas, i)
  emphasis(canvas, i)
  links(canvas, i)
  symbols(canvas, i)
end

local function quote(canvas, from, to)
  for k = from, to do
    canvas:mark(k, 0, { virt_text = { { "▌ ", "OrgPresentQuote" } }, virt_text_pos = "inline" })
    if k == from or k == to then
      canvas:hide(k, 0, #canvas.lines[k])
    else
      canvas:paint(k, "OrgPresentQuoteText")
      inline_markup(canvas, k)
    end
  end
end

-- A block's lines in the middle of the slide, its fences gone with no empty
-- row left behind.
local function center(canvas, from, to, width)
  for _, row in ipairs({ from, to }) do
    canvas:mark(row, 0, { conceal_lines = "" })
  end
  for k = from + 1, to - 1 do
    local line = markup.plain(markup.pretty(canvas.lines[k]))
    local left = draw.indent(cells(line), width)
    if left > 0 then
      canvas:mark(k, 0, { virt_text = { { pad(left) } }, virt_text_pos = "inline" })
    end
    inline_markup(canvas, k)
  end
end

-- The right edge of a panel: its shadow, after a fill of its color.
local function edge(fill)
  return { { fill, "OrgPresentCode" }, { "▌", "OrgPresentShadow" } }
end

-- A block's rows on a panel with a shadow, its language on the first. It is
-- as wide as its longest row, within the slide, and no narrower than `least`.
local function panel(canvas, from, to, label, width, least, lit)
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
      canvas:hide(k, draw.cut(line, w - 3), #line)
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

-- A keyword is drawn as a badge in the color of its state; what a finished
-- task says is struck out.
local badges = {
  TODO = "OrgPresentTodo",
  NEXT = "OrgPresentTodo",
  WAITING = "OrgPresentTodo",
  HOLD = "OrgPresentTodo",
  DONE = "OrgPresentTaskDone",
  CANCELLED = "OrgPresentTaskOff",
  CANCELED = "OrgPresentTaskOff",
}
local finished = { DONE = true, CANCELLED = true, CANCELED = true }

-- A headline's keyword, priority and tags, each in a color of its own.
local function marks(canvas, i, from)
  local line = canvas.lines[i]
  local tags = line:match("%s(:[%w_@#%%:]+:)%s*$")
  local at = tags and #line:match("^(.*)%s:[%w_@#%%:]+:%s*$") or #line
  local word = line:match("^%u+", from + 1)
  if word and slides.todo[word] then
    canvas:hide(i, from, from + #word)
    canvas:mark(i, from, {
      virt_text = { { " " .. word .. " ", badges[word] } },
      virt_text_pos = "inline",
    })
    from = from + #word
    if finished[word] and at > from then
      canvas:mark(i, from, { end_col = at, hl_group = "OrgPresentTaskText" })
    end
  end
  local space, priority = line:match("^(%s*)(%[#%w%])", from + 1)
  if priority then
    local start = from + #space
    canvas:mark(i, start, { end_col = start + #priority, hl_group = "OrgPresentPriority" })
  end
  if tags then
    canvas:mark(i, at + 1, { end_col = at + 1 + #tags, hl_group = "OrgPresentTag" })
  end
end

local function heading(canvas, i, stars)
  canvas:hide(i, 0, #stars + 1)
  canvas:mark(i, 0, {
    virt_text = { { glyphs[math.min(#stars - 1, 3)] .. " ", "@org.headline.level" .. #stars } },
    virt_text_pos = "inline",
  })
  marks(canvas, i, #canvas.lines[i]:match("^%*+%s+"))
end

-- A list item. A checkbox takes the place of the bullet: both would say
-- the same thing twice.
local function bullet(canvas, i, indent)
  local before, box, after = canvas.lines[i]:match("^(%s*[-+*]%s+)%[([ xX%-])%](%s*)")
  canvas:mark(i, #indent, {
    virt_text = { box and boxes[box] or { #indent == 0 and "•" or "◦", "OrgPresentBullet" } },
    virt_text_pos = "overlay",
  })
  if box then
    canvas:hide(i, #before, #before + 3 + math.min(#after, 1))
  end
  local lead, term = canvas.lines[i]:match("^(%s*[-+]%s+)(.-)%s::%f[%s%z]")
  if term and term ~= "" then
    local at = #lead + #term
    canvas:mark(i, #lead, { end_col = at, hl_group = "OrgPresentTerm" })
    canvas:mark(i, at + 1, { end_col = at + 3, conceal = "–" })
  end
end

-- A row of text.
local function text(canvas, i, width)
  local line = canvas.lines[i]
  -- A page break asked for is no text: no row is left for it.
  if paging.is_split(line) then
    canvas:mark(i, 0, { conceal_lines = "" })
    return
  end
  inline_markup(canvas, i)
  local stars = line:match("^(%*%*+)%s")
  local indent, marker = line:match("^(%s*)([-+*])%s")
  if line:match("^%s*%-%-%-%-%-+%s*$") then
    canvas:hide(i, 0, #line)
    canvas:mark(i, 0, {
      virt_text = { { string.rep("─", width), "OrgPresentRule" } },
      virt_text_pos = "inline",
    })
  elseif stars then
    heading(canvas, i, stars)
  elseif marker then
    bullet(canvas, i, indent)
  elseif line:match("^%s*%d+[.)]%s") then
    canvas:mark(i, 0, { end_col = #line:match("^%s*%d+[.)]"), hl_group = "OrgPresentNumber" })
  end
end

-- The last row of the table starting at row i, or nil when none starts there.
local function table_end(lines, i)
  if not lines[i]:match("^%s*|") then
    return nil
  end
  local last = i
  while (lines[last + 1] or ""):match("^%s*|") do
    last = last + 1
  end
  return last
end

-- A table's rows drawn as a grid over the text, which is hidden: borders in
-- the rules' color above and below, and between the rows where a rule is. A
-- row whose cells break goes on in the lines under it.
local function grid(canvas, from, to, width)
  local drawn = draw.grid(vim.list_slice(canvas.lines, from, to), width)
  local function shown(k)
    return not drawn.hidden[k - from + 1]
  end
  local first, last = from, to
  while first < to and not shown(first) do
    first = first + 1
  end
  while last > from and not shown(last) do
    last = last - 1
  end
  for k = from, to do
    if shown(k) then
      canvas:hide(k, 0, #canvas.lines[k])
      -- After the hidden text, not before it: the cursor on column 0 is then
      -- drawn where the row starts, and not past the grid, which scrolls a
      -- window of no 'wrap' sideways.
      local below = vim.list_extend({}, drawn.extra[k - from + 1] or {})
      if k == last then
        below[#below + 1] = drawn.bottom
      end
      canvas:mark(k, #canvas.lines[k], {
        virt_text = drawn.rows[k - from + 1],
        virt_text_pos = "inline",
        virt_lines = #below > 0 and below or nil,
      })
      if k == first then
        canvas:mark(k, 0, { virt_lines = { drawn.top }, virt_lines_above = true })
      end
    else
      canvas:mark(k, 0, { conceal_lines = "" })
    end
  end
end

---@class OrgPresentMark
---@field [1] integer the row, counted from 1
---@field [2] integer the column
---@field [3] table the extmark's options

-- One thing in the slide's text and how it is dressed.
---@class OrgPresentStep
---@field marks OrgPresentMark[]
---@field stop? { row: integer, last: integer } where Tab goes
---@field panel? { from: integer, to: integer, w: integer, lang: string } the code block it is
---@field image? { row: integer, path: string, width: integer } the picture it is
---@field block? OrgPresentRegion the block, which the `blocks` option may draw itself instead
---@field claimed? { row: integer, last: integer } where Tab goes when it does

---@class OrgPresentPlan
---@field lines string[]
---@field width integer columns the slide can use
---@field steps OrgPresentStep[] in the order of the slide

-- A block: the way its kind is drawn, and where Tab stops in it.
---@param region OrgPresentRegion
---@return OrgPresentStep
local function block(lines, width, widths, region)
  local canvas = canvas_of(lines)
  local from, to, kind = region.from, region.to, region.kind
  local step = {
    marks = canvas.marks,
    block = region,
    claimed = { row = from, last = to },
    stop = { row = math.min(from + 1, to), last = to },
  }
  if kind == "quote" then
    quote(canvas, from, to)
  elseif kind == "center" then
    center(canvas, from, to, width - 2)
  else
    local named = (kind == "math" or kind == "diagram") and kind or ""
    local label = kind == "src" and region.lang or named
    local lit = region.hl and blocks.focus(blocks.groups(region.hl)[1] or "")
    step.panel = panel(canvas, from, to, label, width, widths[from], lit)
  end
  return step
end

-- The tables among the lines of a file, each with the marks that draw it as a
-- grid. Rows in a block are code, not a table.
---@param lines string[]
---@param width integer columns the grid can use
---@param regions? OrgPresentRegion[] the blocks in the lines
---@return { from: integer, to: integer, marks: OrgPresentMark[] }[]
function M.tables(lines, width, regions)
  local inside = {}
  for _, region in ipairs(regions or blocks.regions(lines)) do
    for row = region.from, region.to do
      inside[row] = true
    end
  end
  local out, i = {}, 1
  while i <= #lines do
    local last = not inside[i] and table_end(lines, i)
    if last then
      local canvas = canvas_of(lines)
      grid(canvas, i, last, width)
      out[#out + 1] = { from = i, to = last, marks = canvas.marks }
      i = last
    end
    i = i + 1
  end
  return out
end

---@param lines string[]
---@param first integer the row the slide's text starts at
---@param width integer columns the slide can use
---@param dir string the deck's folder, for picture links
---@param widths? table<integer, integer> a least width for the panel starting at a row
---@param regions? OrgPresentRegion[] the blocks in the lines
---@return OrgPresentPlan
function M.plan(lines, first, width, dir, widths, regions)
  local starts = {}
  for _, region in ipairs(regions or blocks.regions(lines)) do
    if not region.open then
      starts[region.from] = region
    end
  end
  widths = widths or {}
  local steps = {}
  local i = first
  while i <= #lines do
    local region = starts[i]
    local image = not region and draw.image(lines[i], dir)
    local last = not region and not image and table_end(lines, i)
    if region then
      steps[#steps + 1] = block(lines, width, widths, region)
      i = region.to
    elseif image then
      local canvas = canvas_of(lines)
      canvas:hide(i, 0, #lines[i])
      steps[#steps + 1] = {
        marks = canvas.marks,
        image = { row = i, path = image, width = #lines[i] },
        stop = { row = i, last = i },
      }
    elseif last then
      local canvas = canvas_of(lines)
      grid(canvas, i, last, width - 2)
      steps[#steps + 1] = { marks = canvas.marks, stop = { row = i, last = last } }
      i = last
    else
      local canvas = canvas_of(lines)
      text(canvas, i, width - 2)
      steps[#steps + 1] = { marks = canvas.marks }
    end
    i = i + 1
  end
  return { lines = lines, width = width, steps = steps }
end

return M
