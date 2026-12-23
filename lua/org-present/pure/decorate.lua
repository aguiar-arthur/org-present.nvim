-- How a slide's text is dressed, with virtual text and highlights: blocks,
-- quotes, headings, lists, tables and emphasis, one function each. This only
-- plans it, row by row; extmarks.lua puts the plan in a buffer.

local blocks = require("org-present.pure.blocks")
local canvas_mod = require("org-present.pure.canvas")
local cells_of = require("org-present.pure.cells")
local draw = require("org-present.pure.draw")
local grid_of = require("org-present.pure.grid")
local inline = require("org-present.pure.inline")
local markup = require("org-present.pure.markup")
local panels = require("org-present.pure.panels")
local paging = require("org-present.pure.paging")
local slides = require("org-present.pure.slides")

local M = {}

local cells = cells_of.cells

local glyphs = { "◆", "◇", "•" }
local boxes = { [" "] = { "☐", "OrgPresentUncheck" }, ["-"] = { "◐", "OrgPresentUncheck" } }
boxes.x = { "✔", "OrgPresentCheck" }
boxes.X = boxes.x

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
  inline.markup(canvas, i)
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
  local drawn = grid_of.grid(vim.list_slice(canvas.lines, from, to), width)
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
      canvas:hide(k, 0, #canvas.lines[k], true)
      -- After the hidden text, not before it: the cursor on column 0 is then
      -- drawn where the row starts, and not past the grid, which scrolls a
      -- window of no 'wrap' sideways.
      canvas:mark(k, #canvas.lines[k], {
        virt_text = drawn.rows[k - from + 1],
        virt_text_pos = "inline",
      }, true)
      -- Two marks at one place show the later one first: the bottom border is
      -- put before the lines the row breaks into, which go above it.
      if k == last then
        canvas:mark(k, #canvas.lines[k], { virt_lines = { drawn.bottom } })
      end
      local extra = drawn.extra[k - from + 1]
      if extra and #extra > 0 then
        canvas:mark(k, #canvas.lines[k], { virt_lines = extra }, true)
      end
      if k == first then
        canvas:mark(k, 0, { virt_lines = { drawn.top }, virt_lines_above = true })
      end
    else
      canvas:mark(k, 0, { conceal_lines = "" }, true)
    end
  end
end

---@class OrgPresentMark
---@field [1] integer the row, counted from 1
---@field [2] integer the column
---@field [3] table the extmark's options
---@field [4]? boolean it draws the row's own text, not a border around it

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
  local canvas = canvas_mod.of(lines)
  local from, to, kind = region.from, region.to, region.kind
  local step = {
    marks = canvas.marks,
    block = region,
    claimed = { row = from, last = to },
    stop = { row = math.min(from + 1, to), last = to },
  }
  if kind == "quote" then
    panels.quote(canvas, from, to)
  elseif kind == "center" then
    panels.center(canvas, from, to, width - 2)
  else
    local named = (kind == "math" or kind == "diagram") and kind or ""
    local label = kind == "src" and region.lang or named
    local lit = region.hl and blocks.focus(blocks.groups(region.hl)[1] or "")
    step.panel = panels.panel(canvas, from, to, label, width, widths[from], lit)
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
      local canvas = canvas_mod.of(lines)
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
      local canvas = canvas_mod.of(lines)
      canvas:hide(i, 0, #lines[i])
      steps[#steps + 1] = {
        marks = canvas.marks,
        image = { row = i, path = image, width = #lines[i] },
        stop = { row = i, last = i },
      }
    elseif last then
      local canvas = canvas_mod.of(lines)
      grid(canvas, i, last, width - 2)
      steps[#steps + 1] = { marks = canvas.marks, stop = { row = i, last = last } }
      i = last
    else
      local canvas = canvas_mod.of(lines)
      text(canvas, i, width - 2)
      steps[#steps + 1] = { marks = canvas.marks }
    end
    i = i + 1
  end
  return { lines = lines, width = width, steps = steps }
end

return M
