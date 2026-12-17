-- Dresses a slide's text in the buffer, with virtual text and highlights:
-- blocks, quotes, headings, lists, tables and emphasis, one function each.

local blocks = require("org-present.blocks")
local draw = require("org-present.draw")
local markup = require("org-present.markup")
local slides = require("org-present.slides")

local M = {}

local cells, pad = draw.cells, draw.pad

local glyphs = { "◆", "◇", "•" }
local boxes = { [" "] = { "☐", "OrgPresentUncheck" }, ["-"] = { "◐", "OrgPresentUncheck" } }
boxes.x = { "✔", "OrgPresentCheck" }
boxes.X = boxes.x

-- The buffer being drawn in. Rows count from 1, as in `lines`.
local Canvas = {}
Canvas.__index = Canvas

function Canvas:mark(i, col, opts)
  opts.priority = 150
  vim.api.nvim_buf_set_extmark(self.buf, self.ns, i - 1, col, opts)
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

local finished = { DONE = true, CANCELLED = true, CANCELED = true }

-- A headline's keyword, priority and tags, each in a color of its own.
local function marks(canvas, i, from)
  local line = canvas.lines[i]
  local word = line:match("^%u+", from + 1)
  if word and slides.todo[word] then
    local hl = finished[word] and "OrgPresentTaskDone" or "OrgPresentTodo"
    canvas:mark(i, from, { end_col = from + #word, hl_group = hl })
    from = from + #word
  end
  local space, priority = line:match("^(%s*)(%[#%w%])", from + 1)
  if priority then
    local at = from + #space
    canvas:mark(i, at, { end_col = at + #priority, hl_group = "OrgPresentPriority" })
  end
  local tags = line:match("%s(:[%w_@#%%:]+:)%s*$")
  if tags then
    local at = #line:match("^(.*)%s:[%w_@#%%:]+:%s*$")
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
-- the rules' color above and below, and between the rows where a rule is.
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
      canvas:mark(k, 0, {
        virt_text = drawn.rows[k - from + 1],
        virt_text_pos = "inline",
        virt_lines = k == last and { drawn.bottom } or nil,
      })
      if k == first then
        canvas:mark(k, 0, { virt_lines = { drawn.top }, virt_lines_above = true })
      end
    else
      canvas:mark(k, 0, { conceal_lines = "" })
    end
  end
end

-- What a slide is dressed with, and what is found as it is.
---@class OrgPresentDress
---@field canvas table where marks go
---@field buf integer
---@field ns integer
---@field lines string[]
---@field width integer
---@field custom? table<string, fun(block: OrgPresentBlock): boolean?>
---@field widths table<integer, integer>
---@field panels { from: integer, to: integer, w: integer, lang: string }[]
---@field stops { row: integer, last: integer }[]

-- Whether the `blocks` option drew the block itself.
---@param dress OrgPresentDress
---@param region OrgPresentRegion
local function own(dress, region)
  local draw_own = (dress.custom or {})[region.lang ~= "" and region.lang or region.kind]
  return draw_own
    and draw_own({
      buf = dress.buf,
      ns = dress.ns,
      from = region.from,
      to = region.to,
      lines = dress.lines,
      width = dress.width,
      kind = region.kind,
      lang = region.lang,
    })
end

-- A block drawn: the way its kind is drawn, and where Tab stops in it.
---@param dress OrgPresentDress
---@param region OrgPresentRegion
local function block(dress, region)
  local canvas, stops = dress.canvas, dress.stops
  local from, to, kind = region.from, region.to, region.kind
  if own(dress, region) then
    stops[#stops + 1] = { row = from, last = to }
    return
  end
  stops[#stops + 1] = { row = math.min(from + 1, to), last = to }
  if kind == "quote" then
    quote(canvas, from, to)
  elseif kind == "center" then
    center(canvas, from, to, dress.width - 2)
  else
    local named = (kind == "math" or kind == "diagram") and kind or ""
    local label = kind == "src" and region.lang or named
    local lit = region.hl and blocks.focus(blocks.groups(region.hl)[1] or "")
    dress.panels[#dress.panels + 1] =
      panel(canvas, from, to, label, dress.width, dress.widths[from], lit)
  end
end

---@param first integer the row the slide's text starts at
---@param width integer columns the slide can use
---@param dir string the deck's folder, for picture links
---@param custom? table<string, fun(block: OrgPresentBlock): boolean?> the `blocks` option
---@param widths? table<integer, integer> a least width for the panel starting at a row
---@param regions? OrgPresentRegion[] the blocks in the lines
---@return { row: integer, path: string, width: integer }[] images
---@return { from: integer, to: integer, w: integer, lang: string }[] panels
---@return { row: integer, last: integer }[] stops where Tab goes
function M.apply(buf, ns, lines, first, width, dir, custom, widths, regions)
  local canvas = setmetatable({ buf = buf, ns = ns, lines = lines }, Canvas)
  local starts = {}
  for _, region in ipairs(regions or blocks.regions(lines)) do
    if not region.open then
      starts[region.from] = region
    end
  end
  local images = {}
  local dress = {
    canvas = canvas,
    buf = buf,
    ns = ns,
    lines = lines,
    width = width,
    custom = custom,
    widths = widths or {},
    panels = {},
    stops = {},
  }
  local stops = dress.stops

  local i = first
  while i <= #lines do
    local region = starts[i]
    local image = not region and draw.image(lines[i], dir)
    local last = not region and not image and table_end(lines, i)
    if region then
      block(dress, region)
      i = region.to
    elseif image then
      canvas:hide(i, 0, #lines[i])
      images[#images + 1] = { row = i, path = image, width = #lines[i] }
      stops[#stops + 1] = { row = i, last = i }
    elseif last then
      stops[#stops + 1] = { row = i, last = last }
      grid(canvas, i, last, width - 2)
      i = last
    else
      text(canvas, i, width - 2)
    end
    i = i + 1
  end
  return images, dress.panels, dress.stops
end

return M
