-- The formulas and diagrams of a slide: what stands for each in its text,
-- and where its picture goes.

local blocks = require("org-present.blocks")
local latex = require("org-present.latex")
local lettering = require("org-present.lettering")
local pictures = require("org-present.pictures")

local M = {}

-- What formulas are drawn with, or nil when they are text: asked for, or
-- the only way here (no pictures, LaTeX or ImageMagick).
---@param priority? OrgPresentPriority
---@return { cell: { width: integer, height: integer, scale: number }, fg: integer, scale: number, priority?: OrgPresentPriority }?
function M.pen(state, priority)
  if not (state.config.images and state.math and latex.ready()) then
    return nil
  end
  local hl = vim.api.nvim_get_hl(0, { name = "OrgPresentMath", link = false })
  local normal = vim.api.nvim_get_hl(0, { name = "OrgPresentNormal", link = false })
  return {
    cell = lettering.cell(),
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

-- The slide's rows with each formula made into a picture replaced by its
-- stand-in (added to found), and every other one written as text: a display
-- formula or a diagram in a panel of its own, one in a line of text with
-- Unicode characters. The second result is where the blocks and panels are.
---@param found OrgPresentFormula[]
---@return string[] out
---@return OrgPresentRegion[] regions
function M.write(rows, pen, width, redraw, found)
  local out, regions, i = {}, {}, 1
  local written = {}
  for _, region in ipairs(blocks.regions(rows)) do
    written[region.from] = region
  end
  local function picture(tex, display, env)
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
      and latex.get(spec, redraw and function(made)
        redraw(made or latex.diagrams[env or ""])
      end)
    local size = path and latex.size(path)
    return size and { path = path, size = size }, spec
  end
  while i <= #rows do
    local row = rows[i]
    local region = written[i]
    local last, tex, env
    if not region then
      last, tex, env = latex.block(rows, i)
    end
    if region then
      -- A block is copied as written; one left open takes the rest of the slide.
      regions[#regions + 1] = blocks.shift({ region }, #out + 1 - region.from)[1]
      vim.list_extend(out, rows, i, region.to)
      i = region.to
    elseif last then
      local made, spec = picture(tex, true, env)
      if made then
        local cell = pen.cell
        local scale = math.min(
          1,
          width * cell.width / made.size.width,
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
        if has_text(rows[last + 1]) then
          out[#out + 1] = ""
        end
      else
        local kind = latex.diagrams[env or ""] and "diagram" or "math"
        local from = #out + 1
        out[from] = ""
        out[#out + 1] = kind == "diagram" and spec and latex.failure(spec) or nil
        vim.list_extend(out, vim.split(tex, "\n"))
        out[#out + 1] = ""
        regions[#regions + 1] = { from = from, to = #out, kind = kind, lang = "" }
      end
      i = last
    elseif row:match("^%s*|") or row:match("^%*+%s") then
      out[#out + 1] = row
    else
      local parts, from = {}, 1
      for _, span in ipairs(latex.inline(row)) do
        parts[#parts + 1] = row:sub(from, span.first - 1)
        local made = picture(span.tex, false)
        if made then
          local cols = inline_cols(math.ceil(made.size.width / pen.cell.width))
          found[#found + 1] = { path = made.path, inline = true, cols = cols, rows = 1 }
          parts[#parts + 1] = vim.fn.nr2char(MARK + #found) .. vim.fn.nr2char(MARK):rep(cols - 1)
        else
          parts[#parts + 1] = latex.text(span.tex)
        end
        from = span.last + 1
      end
      parts[#parts + 1] = row:sub(from)
      out[#out + 1] = table.concat(parts)
    end
    i = i + 1
  end
  return out, regions
end

-- Puts each formula's picture over its stand-in: one in a line of text
-- takes its cells, one on its own rows is centered like a large title.
function M.place(buf, lines, first, found, lettered)
  for row = first, #lines do
    for at, char in lines[row]:gmatch("()(\244[\128-\143][\128-\191][\128-\191])") do
      local f = found[vim.fn.char2nr(char) - MARK]
      if f and f.inline then
        local col = at - 1
        pictures.place(buf, f.path, {
          pos = { row, col },
          range = { row, col, row, col + #char * f.cols },
          conceal = true,
          inline = true,
          max_width = f.cols - 2,
          max_height = 1,
        })
      elseif f then
        lettered[#lettered + 1] = { row = row, path = f.path, rows = f.rows }
      end
    end
  end
end

return M
