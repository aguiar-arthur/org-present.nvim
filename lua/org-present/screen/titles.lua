-- Large titles and headings: text drawn as pictures, in rows of the slide.

local draw = require("org-present.pure.draw")
local images = require("org-present.machine.images")
local inscribe = require("org-present.machine.inscribe")
local lettering = require("org-present.pure.lettering")
local pictures = require("org-present.screen.pictures")

local M = {}

-- Rows of the terminal each is tall. The cover has the room: its title is
-- taller, and author and date are large too.
M.rows = { title = 3, heading = 2, cover = 4, meta = 2 }

---@class OrgPresentPen
---@field cell { width: integer, height: integer, scale: number }
---@field font string
---@field priority? OrgPresentPriority

local function letters(text, rows, group, pen)
  local hl = vim.api.nvim_get_hl(0, { name = group, link = false })
  local normal = vim.api.nvim_get_hl(0, { name = "OrgPresentNormal", link = false })
  return {
    text = text,
    font = pen.font,
    fg = hl.fg or normal.fg or 0xffffff,
    bg = hl.bg or normal.bg or 0,
    rows = rows,
    cell = pen.cell,
    priority = pen.priority,
  }
end

-- What large titles are drawn with, or nil when titles are text: asked
-- for, or the only way here (no pictures, ImageMagick or font).
---@param priority? OrgPresentPriority
---@return OrgPresentPen?
function M.pen(state, priority)
  if not (state.config.images and state.titles == "large" and images.ready()) then
    return nil
  end
  local font = inscribe.font(state.config.title_font)
  return font and { cell = images.cell(), font = font, priority = priority } or nil
end

-- The title's lines as pictures, or nil while one is not made yet (it is
-- being made, and redraw runs once it is) or cannot be.
function M.title(title, width, pen, redraw, rows)
  rows = rows or M.rows.title
  local per = math.max(1, math.floor(width / lettering.columns(rows, pen.cell)))
  local files, missing = {}, 0
  for i, text in ipairs(draw.wrap(title, per)) do
    files[i] = inscribe.get(letters(text, rows, "OrgPresentBigTitle", pen), redraw)
    missing = missing + (files[i] and 0 or 1)
  end
  return missing == 0 and files or nil
end

-- The cover's author and date as pictures, or nil as for the title.
function M.meta(meta, pen, redraw)
  local files, missing = {}, 0
  for i, text in ipairs(meta) do
    files[i] = inscribe.get(letters(text, M.rows.meta, "OrgPresentMeta", pen), redraw)
    missing = missing + (files[i] and 0 or 1)
  end
  return missing == 0 and files or nil
end

-- The cover's author and date, the lines that are not empty.
---@return string[]
function M.meta_lines(slide)
  return vim.tbl_filter(function(line)
    return line ~= ""
  end, slide.meta or {})
end

-- What a slide shows large above its text: its title, and a cover's author
-- and date. Each is nil as for title and meta. Asking is also how they get
-- made, so render draws with it and prefetch uses it ahead of time.
---@return string[]? title
---@return string[]? meta
function M.slide(slide, width, pen, redraw)
  local title = M.title(
    draw.task_title(slide.title, slide.task),
    width,
    pen,
    redraw,
    slide.cover and M.rows.cover or M.rows.title
  )
  local lines = M.meta_lines(slide)
  return title, slide.cover and #lines > 0 and M.meta(lines, pen, redraw) or nil
end

---@return string? the heading as a picture, or nil while it is being made
local task_groups = {
  open = "OrgPresentBigTodo",
  done = "OrgPresentBigDone",
  off = "OrgPresentBigOff",
}

---@param task? string the TODO keyword the heading had: its mark leads it, and its color is the state's
function M.heading(text, pen, redraw, task)
  local group = task_groups[draw.task_state(task)] or "OrgPresentBigHeading"
  return inscribe.get(letters(draw.task_title(text, task), M.rows.heading, group, pen), redraw)
end

function M.put(buf, row, path, width, win, rows, left)
  pictures.place(buf, path, {
    pos = { row, 0 },
    range = { row, 0, row, #(vim.api.nvim_buf_get_lines(buf, row - 1, row, false)[1] or "") },
    conceal = true,
    inline = true,
    max_width = width,
    max_height = rows,
    on_update_pre = pictures.center(buf, row, width, win, false, left),
  })
end

return M
