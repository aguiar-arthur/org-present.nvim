-- The rows of a slide before they are in a window: its title, and the text of
-- a step with formulas written and long lines broken. All it is told of the
-- window is its width and height, and what the pens can draw.

local blocks = require("org-present.pure.blocks")
local draw = require("org-present.pure.draw")
local formulas = require("org-present.screen.formulas")
local slides = require("org-present.pure.slides")
local titles = require("org-present.screen.titles")

local M = {}

---@class OrgPresentPageContext
---@field width integer columns the slide can use
---@field height integer rows the window has, to center a cover in
---@field pen? table what large titles are drawn with, nil for text
---@field formulas? table what formulas are drawn with, nil for text
---@field redraw? fun(path: string?) told when a picture the page asked for is ready

---@class OrgPresentPage
---@field lines string[] the rows of the slide, its title first
---@field decor table<integer, table> virtual text of a title row, by row
---@field lettered { row: integer, path: string, rows: integer, left?: boolean }[] large titles
---@field first integer the row the slide's text starts at
---@field found OrgPresentFormula[] the pictures standing in the text
---@field regions OrgPresentRegion[] the blocks in the text, by row of `lines`

-- A title is rows of their own above the slide's text, each a line left empty
-- for virtual text or a picture to fill.
---@param ctx OrgPresentPageContext
local function heading(slide, ctx)
  local width, pen = ctx.width, ctx.pen
  local rows = slide.cover and titles.rows.cover or titles.rows.title
  local made, metas
  if pen then
    made, metas = titles.slide(slide, width, pen, ctx.redraw)
  end
  local title = draw.heading(draw.task_title(slide.title, slide.task), width)
  local page = { lines = {}, decor = {}, lettered = {} }
  local function add(chunks)
    page.lines[#page.lines + 1] = ""
    page.decor[#page.lines] = chunks
  end
  local function large(path, tall)
    add()
    page.lettered[#page.lettered + 1] = { row = #page.lines, path = path, rows = tall }
  end
  local function title_rows()
    if made then
      for _, path in ipairs(made) do
        large(path, rows)
      end
    else
      for _, row in ipairs(title) do
        add(row)
      end
    end
  end
  if not slide.cover then
    add()
    title_rows()
    add()
    return page
  end
  local meta = titles.meta_lines(slide)
  metas = made and metas or nil
  local tall = made and #made * rows or #title
  local height = tall + (#meta > 0 and 1 + (metas and #metas * titles.rows.meta or #meta) or 0)
  for _ = 1, math.max(0, math.floor((ctx.height - height) / 2)) do
    add()
  end
  title_rows()
  if #meta > 0 then
    add()
  end
  for i, m in ipairs(meta) do
    if metas then
      large(metas[i], titles.rows.meta)
    else
      add({ { draw.centered(m, width), "OrgPresentMeta" } })
    end
  end
  return page
end

-- The rows of a step, added under the title.
---@param ctx OrgPresentPageContext
local function body(slide, step, page, ctx)
  local found = {}
  local rows, written =
    formulas.write(slide.steps[step], ctx.formulas, ctx.width - 2, ctx.redraw, found)
  local wrapped, regions = draw.reflow(rows, ctx.width - 2, written)
  local shown = blocks.unescape(wrapped, regions)
  regions = blocks.shift(regions, #page.lines)
  vim.list_extend(page.lines, shown)
  return found, regions
end

-- The text of a headline one level below the slide's, which is drawn large.
---@param level integer the slide's level
---@return string? text
---@return string? task the TODO keyword it had
function M.large_heading(level, line)
  local depth, text, task = slides.heading(line)
  if depth == level + 1 and text ~= "" then
    return text, task
  end
end

---@param slide table
---@param step integer
---@param ctx OrgPresentPageContext
---@return OrgPresentPage
function M.compose(slide, step, ctx)
  local page = heading(slide, ctx)
  page.first = slide.cover and 1 or #page.lines + 1
  if not slide.cover then
    page.found, page.regions = body(slide, step, page, ctx)
  end
  return page
end

return M
