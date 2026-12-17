-- Draws the slide the presentation is on: its title, its text with blocks,
-- formulas and pictures, and the footer.

local blocks = require("org-present.blocks")
local cache = require("org-present.cache")
local cursor = require("org-present.cursor")
local decorate = require("org-present.decorate")
local draw = require("org-present.draw")
local formulas = require("org-present.formulas")
local outputs = require("org-present.outputs")
local pictures = require("org-present.pictures")
local slides = require("org-present.slides")
local titles = require("org-present.titles")
local ui = require("org-present.ui")

local M = {}

local ns = vim.api.nvim_create_namespace("org_present")

function M.emit(name, state)
  local slide = state.slides[state.index]
  vim.api.nvim_exec_autocmds("User", {
    pattern = name,
    data = {
      index = state.index,
      total = #state.slides,
      step = state.step,
      steps = #slide.steps,
      title = slide.title,
    },
  })
end

function M.footer(state)
  if not state.win:valid() then
    return
  end
  local win = state.win.win
  local slide = state.slides[state.index]
  local top = vim.api.nvim_win_call(win, function()
    return vim.fn.line("w0")
  end)
  local below = vim.api.nvim_win_text_height(win, { start_row = top - 1 }).all
    > vim.api.nvim_win_get_height(win)
  local above = top > 1
  state.win:footer(draw.footer({
    index = state.index,
    total = #state.slides,
    step = state.step,
    steps = #slide.steps,
    elapsed = math.floor((vim.uv.hrtime() - state.started) / 1e9),
    duration = state.duration,
    notes = #slide.notes > 0,
    pending = cache.pending(),
    more = below and above and "↕" or below and "↓" or above and "↑" or nil,
    width = vim.api.nvim_win_get_width(win),
  }))
end

-- A title is rows of their own above the slide's text, each a line left empty
-- for virtual text or a picture to fill.
local function heading(state, slide, width, pen, redraw)
  local rows = slide.cover and titles.rows.cover or titles.rows.title
  local made, metas
  if pen then
    made, metas = titles.slide(slide, width, pen, redraw)
  end
  local title = draw.heading(slide.title, width)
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
  for _ = 1, math.max(0, math.floor((vim.api.nvim_win_get_height(state.win.win) - height) / 2)) do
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

-- The rows of the current step, under the title.
local function body(state, slide, page, width, redraw)
  local found = {}
  local rows, written =
    formulas.write(slide.steps[state.step], formulas.pen(state), width - 2, redraw, found)
  local wrapped, regions = draw.reflow(rows, width - 2, written)
  local shown = blocks.unescape(wrapped, regions)
  regions = blocks.shift(regions, #page.lines)
  vim.list_extend(page.lines, shown)
  return found, regions
end

-- The text of a headline one level below the slide's, which is drawn large.
local function large_heading(state, line)
  local depth, text = slides.heading(line)
  return depth == state.config.level + 1 and text ~= "" and text or nil
end

-- A headline one level below the slide's, large, outside the blocks.
local function large_headings(state, page, first, pen, redraw)
  local in_block = {}
  for _, panel in ipairs(state.panels) do
    for row = panel.from, panel.to do
      in_block[row] = true
    end
  end
  local buf = state.win.buf
  for row = first, pen and #page.lines or 0 do
    local text = not in_block[row] and large_heading(state, page.lines[row])
    local path = text and titles.heading(text, pen, redraw)
    if path then
      vim.api.nvim_buf_clear_namespace(buf, ns, row - 1, row)
      page.lettered[#page.lettered + 1] =
        { row = row, path = path, rows = titles.rows.heading, left = true }
    end
  end
end

-- The least width of each panel: what was printed under it fits.
local function output_widths(state)
  local widths = {}
  for from, rows in pairs(state.outputs[state.index] or {}) do
    for _, row in ipairs(rows) do
      widths[from] = math.max(widths[from] or 0, vim.fn.strdisplaywidth(row[1]) + 4)
    end
  end
  return widths
end

-- Draws the text of a slide once its lines are in the buffer.
local function dress(state, page, first, width, pen, redraw, found, regions)
  local buf, win, lines = state.win.buf, state.win.win, page.lines
  local images
  images, state.panels, state.stops = decorate.apply(
    buf,
    ns,
    lines,
    first,
    width,
    state.dir,
    state.config.blocks,
    output_widths(state),
    regions
  )
  large_headings(state, page, first, pen, redraw)
  local alone = #images == 1
  for row = first, #lines do
    alone = alone and (row == images[1].row or lines[row]:match("^%s*$") ~= nil)
  end
  for _, image in ipairs(images) do
    pictures.show(buf, image, width, win, alone, state.config.images)
  end
  formulas.place(buf, lines, first, found, page.lettered)
  for _, panel in ipairs(state.panels) do
    outputs.paint(state, panel)
  end
end

-- A step that adds more than the window holds leaves its new rows below it:
-- scroll just far enough that the last of them shows.
local function scroll_to_end(win, buf)
  local height = vim.api.nvim_win_get_height(win)
  local function fits(top)
    return vim.api.nvim_win_text_height(win, { start_row = top - 1 }).all <= height
  end
  if fits(1) then
    return
  end
  local top = vim.api.nvim_buf_line_count(buf)
  while top > 1 and fits(top - 1) do
    top = top - 1
  end
  vim.api.nvim_win_call(win, function()
    vim.fn.winrestview({ topline = top, lnum = top })
  end)
end

-- Pictures take their rows a moment after the slide is drawn, and the end
-- of a step is lower down once they have: scroll again as they arrive,
-- until the presenter moves or another slide is drawn.
local function reveal(state)
  local win, buf = state.win.win, state.win.buf
  local token = {}
  state.revealing = token
  local function scroll()
    scroll_to_end(win, buf)
    cursor.rest(state)
  end
  for _, wait in ipairs({ 0, 60, 250 }) do
    local function again()
      if
        state.revealing == token
        and not state.closed
        and not state.moved
        and state.win:valid()
      then
        scroll()
      end
    end
    if wait == 0 then
      again()
    else
      vim.defer_fn(again, wait)
    end
  end
end

---@param mode? "keep"|"reveal" keep: leave the view and the cursor where they are; reveal: show the end of a step that goes past the window
function M.render(state, mode)
  state.revealing = nil
  local slide = state.slides[state.index]
  local win = state.win.win
  local view = mode == "keep" and vim.api.nvim_win_call(win, vim.fn.winsaveview)
  local width = vim.api.nvim_win_get_width(win) - 4
  local index = state.index
  -- Pictures that become ready together redraw the slide once. The slide
  -- had other rows before them (the title band), so a cursor that has not
  -- moved goes back to where the slide starts, not to the same row number.
  local function redraw(path)
    if not path or state.redraw then
      return
    end
    state.redraw = true
    vim.defer_fn(function()
      state.redraw = nil
      if state.closed or state.index ~= index or not state.win:valid() then
        return
      end
      local now = vim.api.nvim_win_call(state.win.win, vim.fn.winsaveview)
      M.render(state, not (now.lnum == state.first and now.topline == 1) and "keep" or nil)
    end, 20)
  end
  local pen = titles.pen(state)
  local page = heading(state, slide, width, pen, redraw)
  local first = slide.cover and 1 or #page.lines + 1
  local found, regions
  if not slide.cover then
    found, regions = body(state, slide, page, width, redraw)
  end
  state.first = math.min(#page.lines, first)
  local buf = state.win.buf
  state.panels, state.styled, state.stops, state.marks = {}, {}, {}, {}
  pictures.clean(buf)
  vim.api.nvim_buf_clear_namespace(buf, ns, 0, -1)
  outputs.clean(state, buf)
  state.win:set_lines(page.lines)
  for row, chunks in pairs(page.decor) do
    vim.api.nvim_buf_set_extmark(
      buf,
      ns,
      row - 1,
      0,
      { virt_text = chunks, virt_text_pos = "inline" }
    )
  end
  if not slide.cover then
    dress(state, page, first, width, pen, redraw, found, regions)
  end
  for _, big in ipairs(page.lettered) do
    titles.put(buf, big.row, big.path, width, win, big.rows, big.left)
  end
  vim.wo[win].foldenable = false
  if view then
    vim.api.nvim_win_call(win, function()
      vim.fn.winrestview(view)
    end)
  else
    vim.api.nvim_win_set_cursor(win, { math.min(#page.lines, first), 0 })
    vim.api.nvim_win_call(win, function()
      vim.fn.winrestview({ topline = 1 })
    end)
    cursor.rest(state)
    if mode == "reveal" then
      reveal(state)
    end
  end
  if state.notes and state.notes:valid() then
    state.notes:set_lines(ui.notes_lines(slide))
  end
  M.footer(state)
end

---Goes to a slide and a step of it, "last" for its last.
---@param step? integer|"last"
function M.go(state, index, step)
  local index_before, step_before = state.index, state.step
  state.index = math.max(1, math.min(#state.slides, index))
  local steps = #state.slides[state.index].steps
  state.step = math.max(1, math.min(steps, step == "last" and steps or step or 1))
  M.render(state, state.index == index_before and state.step > step_before and "reveal" or nil)
  M.emit("OrgPresentSlide", state)
end

-- The large title and headings of a slide, made ahead of time.
local function make_titles(state, slide, width, pen)
  local title, meta = titles.slide(slide, width, pen, pictures.load)
  vim.iter(title or {}):each(pictures.load)
  vim.iter(meta or {}):each(pictures.load)
  for _, line in ipairs(slide.steps and slide.steps[#slide.steps] or {}) do
    local text = large_heading(state, line)
    if text then
      pictures.load(titles.heading(text, pen, pictures.load))
    end
  end
end

-- prefetch, once the window has stopped changing size: dragging it fires
-- a resize for every step, and each asks for new pictures.
function M.prefetch_soon(state)
  local token = {}
  state.prefetching = token
  vim.defer_fn(function()
    if state.prefetching == token and not state.closed and state.win:valid() then
      M.prefetch(state)
    end
  end, 300)
end

-- Starts making the pictures of every slide: large titles and headings,
-- formulas and diagrams. They are made in the background, a few at a time,
-- from the slide on screen onward and then the ones before it, and a
-- picture the slide being shown needs jumps the line. Moving to a slide
-- finds its pictures made.
function M.prefetch(state)
  -- What waited from before is for another size or other colors.
  cache.forget_later()
  local width = vim.api.nvim_win_get_width(state.win.win) - 4
  local formula, pen = formulas.pen(state, "later"), titles.pen(state, "later")
  if not (formula or pen) then
    return
  end
  local order = {}
  for i = state.index, #state.slides do
    order[#order + 1] = i
  end
  for i = 1, state.index - 1 do
    order[#order + 1] = i
  end
  for _, i in ipairs(order) do
    local slide = state.slides[i]
    if pen then
      make_titles(state, slide, width, pen)
    end
    if formula and not slide.cover then
      formulas.write(slide.steps[#slide.steps], formula, width - 2, nil, {})
    end
  end
end

return M
