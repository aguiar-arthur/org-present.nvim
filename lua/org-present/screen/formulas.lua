-- The formulas and diagrams of a slide: what stands for each in its text,
-- and where its picture goes.

local blocks = require("org-present.pure.blocks")
local images = require("org-present.machine.images")
local latex = require("org-present.pure.latex")
local pictures = require("org-present.screen.pictures")
local typeset = require("org-present.machine.typeset")

local M = {}

-- What formulas are drawn with, or nil when they are text: asked for, or
-- the only way here (no pictures, LaTeX or ImageMagick).
---@param priority? OrgPresentPriority
---@return { cell: { width: integer, height: integer, scale: number }, fg: integer, scale: number, priority?: OrgPresentPriority }?
function M.pen(state, priority)
  if not (state.config.images and state.math and typeset.ready()) then
    return nil
  end
  local hl = vim.api.nvim_get_hl(0, { name = "OrgPresentMath", link = false })
  local normal = vim.api.nvim_get_hl(0, { name = "OrgPresentNormal", link = false })
  return {
    cell = images.cell(),
    fg = hl.fg or normal.fg or 0xffffff,
    scale = state.config.math_scale,
    priority = priority,
    header = state.header,
    -- A tall diagram is shrunk to leave room for its slide's title and text.
    rows = math.max(1, math.floor(vim.api.nvim_win_get_height(state.win.win) * 0.65)),
  }
end

-- A formula made into a picture stands in the slide's text as a run of
-- characters from Unicode's last private plane, as many cells wide as the
-- picture will be: the slide wraps around it like a word, and the picture
-- is put over it. Its first character tells which formula it is.
local MARK = 0x100000

-- snacks.nvim lays a picture in a line of text over the cells it fits in
-- and one more on each side. Asked to fit it in two cells fewer, it takes
-- the picture's own width; a picture under four cells keeps its margins.
local function inline_cols(cols)
  return cols >= 4 and cols or cols + 2
end

---@param row? string
---@return boolean whether it is a row with something written on it
local function has_text(row)
  return row ~= nil and row:match("%S") ~= nil
end

---@class OrgPresentFormula
---@field path string the picture
---@field inline boolean in a line of text, or on its own rows
---@field cols integer cells wide
---@field rows integer rows tall

-- What a formula is made into while a slide's rows are written.
---@class OrgPresentWriter
---@field pen table what formulas are drawn with, or nil for text
---@field width integer
---@field redraw? fun(path: string?)
---@field found OrgPresentFormula[]
---@field out string[] the rows written so far
---@field regions OrgPresentRegion[]

---@param writer OrgPresentWriter
---@return { path: string, size: { width: integer, height: integer } }? made the picture, when it is ready
---@return table? spec what it was asked for, nil when formulas are text
local function picture(writer, tex, display, env)
  local pen, redraw = writer.pen, writer.redraw
  local spec = pen
    and {
      tex = tex,
      display = display,
      env = env,
      header = pen.header,
      fg = pen.fg,
      scale = display and pen.scale or nil,
      priority = pen.priority,
      cell = pen.cell,
    }
  -- A diagram that fails redraws too, to say why.
  local path = spec
    and typeset.get(spec, redraw and function(made)
      redraw(made or latex.diagrams[env or ""])
    end)
  local size = path and typeset.size(path)
  return size and { path = path, size = size }, spec
end

-- A display formula or a diagram: its stand-in on a row of its own, or, when
-- it is no picture, its text on a panel. `after` is the row that follows it.
---@param writer OrgPresentWriter
local function display(writer, tex, env, after)
  local out, found, pen = writer.out, writer.found, writer.pen
  local made, spec = picture(writer, tex, true, env)
  if made then
    local cell = pen.cell
    local scale = math.min(
      1,
      writer.width * cell.width / made.size.width,
      pen.rows * cell.height / made.size.height
    )
    found[#found + 1] = {
      path = made.path,
      inline = false,
      cols = math.ceil(made.size.width * scale / cell.width),
      rows = math.max(1, math.ceil(made.size.height * scale / cell.height)),
    }
    -- A picture is no text: a line that touches it above or below
    -- reads as part of it, so one that does gets a row of air.
    if has_text(out[#out]) then
      out[#out + 1] = ""
    end
    -- One row: snacks.nvim adds the picture's other rows below it.
    out[#out + 1] = vim.fn.nr2char(MARK + #found)
    if has_text(after) then
      out[#out + 1] = ""
    end
  else
    local kind = latex.diagrams[env or ""] and "diagram" or "math"
    local from = #out + 1
    out[from] = ""
    out[#out + 1] = kind == "diagram" and spec and typeset.failure(spec) or nil
    vim.list_extend(out, vim.split(tex, "\n"))
    out[#out + 1] = ""
    writer.regions[#writer.regions + 1] = { from = from, to = #out, kind = kind, lang = "" }
  end
end

-- A row of text with each formula in it made a stand-in, or Unicode text.
---@param writer OrgPresentWriter
---@return string
local function inline(writer, row)
  local parts, from = {}, 1
  for _, span in ipairs(latex.inline(row)) do
    parts[#parts + 1] = row:sub(from, span.first - 1)
    local made = picture(writer, span.tex, false)
    if made then
      local cols = inline_cols(math.ceil(made.size.width / writer.pen.cell.width))
      writer.found[#writer.found + 1] = { path = made.path, inline = true, cols = cols, rows = 1 }
      parts[#parts + 1] = vim.fn.nr2char(MARK + #writer.found) .. vim.fn.nr2char(MARK):rep(cols - 1)
    else
      parts[#parts + 1] = latex.text(span.tex)
    end
    from = span.last + 1
  end
  parts[#parts + 1] = row:sub(from)
  return table.concat(parts)
end

-- The slide's rows with each formula made into a picture replaced by its
-- stand-in (added to found), and every other one written as text: a display
-- formula or a diagram in a panel of its own, one in a line of text with
-- Unicode characters. The second result is where the blocks and panels are.
---@param found OrgPresentFormula[]
---@return string[] out
---@return OrgPresentRegion[] regions
function M.write(rows, pen, width, redraw, found)
  local writer =
    { pen = pen, width = width, redraw = redraw, found = found, out = {}, regions = {} }
  local written = {}
  for _, region in ipairs(blocks.regions(rows)) do
    written[region.from] = region
  end
  local i = 1
  while i <= #rows do
    local row, region = rows[i], written[i]
    local last, tex, env
    if not region then
      last, tex, env = latex.block(rows, i)
    end
    if region then
      -- A block is copied as written; one left open takes the rest of the slide.
      writer.regions[#writer.regions + 1] =
        blocks.shift({ region }, #writer.out + 1 - region.from)[1]
      vim.list_extend(writer.out, rows, i, region.to)
      i = region.to
    elseif last then
      display(writer, tex, env, rows[last + 1])
      i = last
    elseif row:match("^%s*|") or row:match("^%*+%s") then
      writer.out[#writer.out + 1] = row
    else
      writer.out[#writer.out + 1] = inline(writer, row)
    end
    i = i + 1
  end
  return writer.out, writer.regions
end

-- Calls `fn` for each formula's stand-in in the rows `first` to `last`.
local function each(lines, first, last, found, fn)
  for row = first, last or #lines do
    for at, char in lines[row]:gmatch("()(\244[\128-\143][\128-\191][\128-\191])") do
      local f = found[vim.fn.char2nr(char) - MARK]
      if f then
        fn(row, at - 1, char, f)
      end
    end
  end
end

---@return table<integer, integer> the rows each formula on its own takes, by the row of its stand-in
function M.tall(lines, first, found)
  local out = {}
  each(lines, first, nil, found, function(row, _, _, f)
    if not f.inline then
      out[row] = f.rows
    end
  end)
  return out
end

-- Puts each formula's picture over its stand-in: one in a line of text
-- takes its cells, one on its own rows is centered like a large title.
---@param last? integer the last row to look in
function M.place(buf, lines, first, found, lettered, last)
  each(lines, first, last, found, function(row, col, char, f)
    if f.inline then
      pictures.place(buf, f.path, {
        pos = { row, col },
        range = { row, col, row, col + #char * f.cols },
        conceal = true,
        inline = true,
        max_width = f.cols - 2,
        max_height = 1,
      })
    else
      lettered[#lettered + 1] = { row = row, path = f.path, rows = f.rows }
    end
  end)
end

return M
