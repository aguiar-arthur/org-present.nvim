-- Dresses a slide's text in the buffer, with virtual text and highlights:
-- blocks, quotes, headings, lists, tables and emphasis, one function each.

local blocks = require("org-present.blocks")
local draw = require("org-present.draw")
local markup = require("org-present.markup")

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

local function emphasis(canvas, i)
  for _, span in ipairs(markup.spans(canvas.lines[i])) do
    canvas:hide(i, span.first - 1, span.first)
    canvas:hide(i, span.last - 1, span.last)
    canvas:mark(i, span.first, { end_col = span.last - 1, hl_group = "@org." .. span.kind })
  end
end

local function quote(canvas, from, to)
  for k = from, to do
    canvas:mark(k, 0, { virt_text = { { "▌ ", "OrgPresentQuote" } }, virt_text_pos = "inline" })
    if k == from or k == to then
      canvas:hide(k, 0, #canvas.lines[k])
    else
      canvas:paint(k, "OrgPresentQuoteText")
      emphasis(canvas, k)
    end
  end
end

-- A block's rows on a panel with a shadow, its language on the first. It is
-- as wide as its longest row, within the slide, and no narrower than `least`.
local function panel(canvas, from, to, label, width, least)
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
  local gap = label ~= "" and { { { pad(w), "OrgPresentCode" }, { "▌", "OrgPresentShadow" } } }
  canvas:mark(from, 0, { virt_text = top, virt_text_pos = "inline", virt_lines = gap or nil })
  for k = from + 1, to - 1 do
    local line, fill = lines[k], { pad(w - 2 - cells(lines[k])), "OrgPresentCode" }
    if cells(line) > w - 2 then
      canvas:hide(k, draw.cut(line, w - 3), #line)
      fill = { "…", "OrgPresentCode" }
    end
    canvas:paint(k, "OrgPresentCode")
    canvas:mark(k, 0, { virt_text = { { "  ", "OrgPresentCode" } }, virt_text_pos = "inline" })
    canvas:mark(k, #line, {
      virt_text = { fill, { "▌", "OrgPresentShadow" } },
      virt_text_pos = "inline",
    })
  end
  canvas:hide(to, 0, #lines[to])
  canvas:mark(to, 0, {
    virt_text = { { pad(w), "OrgPresentCode" }, { "▌", "OrgPresentShadow" } },
    virt_text_pos = "inline",
    virt_lines = { { { " " }, { string.rep("▀", w - 1) .. "▘", "OrgPresentShadow" } } },
  })
  return { from = from, to = to, w = w, lang = label }
end

local function heading(canvas, i, stars)
  canvas:hide(i, 0, #stars + 1)
  canvas:mark(i, 0, {
    virt_text = { { glyphs[math.min(#stars - 1, 3)] .. " ", "@org.headline.level" .. #stars } },
    virt_text_pos = "inline",
  })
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
end

-- A row of text. `head` is false once a table's rule has been seen, so that
-- the rows under it are not painted as its header.
---@return false? head for the next row
local function text(canvas, i, head)
  local line = canvas.lines[i]
  emphasis(canvas, i)
  local stars = line:match("^(%*%*+)%s")
  local indent, marker = line:match("^(%s*)([-+*])%s")
  if stars then
    heading(canvas, i, stars)
  elseif marker then
    bullet(canvas, i, indent)
  elseif line:match("^%s*%d+[.)]%s") then
    canvas:mark(i, 0, { end_col = #line:match("^%s*%d+[.)]"), hl_group = "OrgPresentNumber" })
  elseif line:match("^%s*|[-+]") then
    canvas:paint(i, "OrgPresentTableRule")
    return false
  elseif line:match("^%s*|") then
    if head == nil and (canvas.lines[i + 1] or ""):match("^%s*|[-+]") then
      canvas:paint(i, "OrgPresentTableHead")
    end
    return head
  end
end

-- The last row of the table starting at row i, or nil when none starts there.
local function table_end(lines, i)
  if not lines[i]:match("^%s*|") or (lines[i - 1] or ""):match("^%s*|") then
    return nil
  end
  local last = i
  while (lines[last + 1] or ""):match("^%s*|") do
    last = last + 1
  end
  return last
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
  local images, panels, stops = {}, {}, {}

  -- Whether the `blocks` option drew the block itself.
  local function own(region)
    local draw_own = (custom or {})[region.lang ~= "" and region.lang or region.kind]
    return draw_own
      and draw_own({
        buf = buf,
        ns = ns,
        from = region.from,
        to = region.to,
        lines = lines,
        width = width,
        kind = region.kind,
        lang = region.lang,
      })
  end

  local function block(region)
    local from, to, kind = region.from, region.to, region.kind
    if own(region) then
      stops[#stops + 1] = { row = from, last = to }
      return
    end
    stops[#stops + 1] = { row = math.min(from + 1, to), last = to }
    if kind == "quote" then
      quote(canvas, from, to)
    else
      local named = (kind == "math" or kind == "diagram") and kind or ""
      local label = kind == "src" and region.lang or named
      panels[#panels + 1] = panel(canvas, from, to, label, width, (widths or {})[from])
    end
  end

  local i, head = first, nil
  while i <= #lines do
    local region = starts[i]
    local image = not region and draw.image(lines[i], dir)
    if region then
      block(region)
      i, head = region.to, nil
    elseif image then
      canvas:hide(i, 0, #lines[i])
      images[#images + 1] = { row = i, path = image, width = #lines[i] }
      stops[#stops + 1] = { row = i, last = i }
      head = nil
    else
      local last = table_end(lines, i)
      if last then
        stops[#stops + 1] = { row = i, last = last }
      end
      head = text(canvas, i, head)
    end
    i = i + 1
  end
  return images, panels, stops
end

return M
