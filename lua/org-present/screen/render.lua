-- Draws the slide the presentation is on: its title, its text with blocks,
-- formulas and pictures, and the footer.

local cache = require("org-present.machine.cache")
local cursor = require("org-present.screen.cursor")
local extmarks = require("org-present.screen.extmarks")
local draw = require("org-present.pure.draw")
local footer = require("org-present.pure.footer")
local formulas = require("org-present.screen.formulas")
local outputs = require("org-present.screen.outputs")
local pagelib = require("org-present.screen.page")
local pages = require("org-present.screen.pages")
local pictures = require("org-present.screen.pictures")
local titles = require("org-present.screen.titles")
local ui = require("org-present.screen.ui")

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
  state.win:footer(footer.footer({
    index = state.index,
    total = #state.slides,
    step = state.step,
    steps = #slide.steps,
    elapsed = math.floor((vim.uv.hrtime() - state.started) / 1e9),
    duration = state.duration,
    notes = #slide.notes > 0,
    pending = cache.pending(),
    more = below and above and "↕" or below and "↓" or above and "↑" or nil,
    part = state.part,
    parts = #state.view.parts,
    width = vim.api.nvim_win_get_width(win),
  }))
end

-- A headline one level below the slide's, large, outside the blocks.
local function large_headings(state, page, first, pen, redraw)
  local in_block = {}
  for _, panel in ipairs(state.view.panels) do
    for row = panel.from, panel.to do
      in_block[row] = true
    end
  end
  local buf = state.win.buf
  for row = first, pen and #page.lines or 0 do
    local text, task
    if not in_block[row] then
      text, task = pagelib.large_heading(state.config.level, page.lines[row])
    end
    local path = text and titles.heading(text, pen, redraw, task)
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

-- A picture's height is known only once it is loaded: the slide is drawn
-- again when that changes how it is cut into pages.
local function learned(state, image, redraw)
  return function(rows)
    if state.tall[image.path] ~= rows then
      state.tall[image.path] = rows
      if #state.view.parts > 1 or rows - 1 > state.view.spare then
        redraw(image.path)
      end
    end
  end
end

-- Draws the text of a slide once its lines are in the buffer.
local function dress(state, page, first, width, pen, redraw)
  local buf, win, lines = state.win.buf, state.win.win, page.lines
  local images
  images, state.view.panels, state.view.stops = extmarks.apply(
    buf,
    ns,
    lines,
    first,
    width,
    state.dir,
    state.config.blocks,
    output_widths(state),
    page.regions
  )
  large_headings(state, page, first, pen, redraw)
  local part = pages.fit(state, page, first, images)
  local function shown(thing)
    return pages.shows(state, thing.row)
  end
  images = vim.tbl_filter(shown, images)
  state.view.stops = vim.tbl_filter(shown, state.view.stops)
  local alone = #images == 1
  for row = part.from, part.to do
    alone = alone and (row == images[1].row or lines[row]:match("^%s*$") ~= nil)
  end
  for _, image in ipairs(images) do
    pictures.show(buf, image, width, win, alone, state.config.images, learned(state, image, redraw))
  end
  formulas.place(buf, lines, part.from, page.found, page.lettered, part.to)
  for _, panel in ipairs(state.view.panels) do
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
  state.pending.revealing = token
  local function scroll()
    scroll_to_end(win, buf)
    cursor.rest(state)
  end
  for _, wait in ipairs({ 0, 60, 250 }) do
    local function again()
      if
        state.pending.revealing == token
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

-- Pictures that become ready together redraw the slide once. The slide
-- had other rows before them (the title band), so a cursor that has not
-- moved goes back to where the slide starts, not to the same row number.
---@param index integer the slide the pictures are for
---@return fun(path: string?) redraw
local function redrawer(state, index)
  return function(path)
    if not path or state.pending.redraw then
      return
    end
    state.pending.redraw = true
    vim.defer_fn(function()
      state.pending.redraw = nil
      if state.closed or state.index ~= index or not state.win:valid() then
        return
      end
      local now = vim.api.nvim_win_call(state.win.win, vim.fn.winsaveview)
      M.render(state, not (now.lnum == state.view.first and now.topline == 1) and "keep" or nil)
    end, 20)
  end
end

-- Puts a page's rows in the window's buffer, with what its title rows hold.
-- What was found in the slide drawn before is dropped: `first` is the row
-- the slide starts at.
local function write(state, page, first)
  local buf = state.win.buf
  state.view = {
    first = first,
    text = first,
    parts = {},
    spare = 0,
    panels = {},
    styled = {},
    stops = {},
    marks = {},
  }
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
end

-- Where the view and the cursor are left: as they were, or at the first row
-- of the page shown, from the top.
local function settle(state, page, view, mode)
  local win = state.win.win
  local part = state.view.part
  if view and part and view.lnum >= state.view.text and not pages.shows(state, view.lnum) then
    view = nil
  end
  if view then
    vim.api.nvim_win_call(win, function()
      vim.fn.winrestview(view)
    end)
    return
  end
  vim.api.nvim_win_set_cursor(win, { math.min(#page.lines, state.view.first), 0 })
  vim.api.nvim_win_call(win, function()
    vim.fn.winrestview({ topline = 1 })
  end)
  cursor.rest(state)
  if mode == "reveal" then
    reveal(state)
  end
end

---@param mode? "keep"|"reveal" keep: leave the view and the cursor where they are; reveal: show the end of a step that goes past the window
function M.render(state, mode)
  state.pending.revealing = nil
  local slide = state.slides[state.index]
  local win = state.win.win
  local view = mode == "keep" and vim.api.nvim_win_call(win, vim.fn.winsaveview)
  local width = vim.api.nvim_win_get_width(win) - 4
  local redraw = redrawer(state, state.index)
  local pen = titles.pen(state)
  local page = pagelib.compose(slide, state.step, {
    width = width,
    height = vim.api.nvim_win_get_height(win),
    pen = pen,
    formulas = not slide.cover and formulas.pen(state) or nil,
    redraw = redraw,
  })
  local first = page.first
  write(state, page, math.min(#page.lines, first))
  if not slide.cover then
    dress(state, page, first, width, pen, redraw)
  end
  for _, big in ipairs(page.lettered) do
    if pages.shows(state, big.row) then
      titles.put(state.win.buf, big.row, big.path, width, win, big.rows, big.left)
    end
  end
  vim.wo[win].foldenable = false
  settle(state, page, view, mode)
  if state.notes and state.notes:valid() then
    state.notes:set_lines(ui.notes_lines(slide))
  end
  M.footer(state)
end

---Goes to a slide, a step of it and a page of the step, "last" for the last of each.
---@param step? integer|"last"
---@param part? integer|"last"|"new" "new": the page where what the step adds starts
function M.go(state, index, step, part)
  local index_before, step_before = state.index, state.step
  state.index = math.max(1, math.min(#state.slides, index))
  local steps = #state.slides[state.index].steps
  state.step = math.max(1, math.min(steps, step == "last" and steps or step or 1))
  local grows = state.index == index_before and state.step > step_before
  if part == "new" and grows then
    -- The rows of the step before are the start of this one's: what comes
    -- after them is new.
    state.grown = vim.api.nvim_buf_line_count(state.win.buf) - state.view.text + 1
    state.part = 0
  else
    state.part = (part == "last" or part == "new") and math.huge or part or 1
  end
  M.render(state, grows and "reveal" or nil)
  M.emit("OrgPresentSlide", state)
end

return M
