local blocks = require("org-present.blocks")
local colors = require("org-present.colors")
local configure = require("org-present.config")
local cursor = require("org-present.cursor")
local draw = require("org-present.draw")
local latex = require("org-present.latex")
local lettering = require("org-present.lettering")
local run = require("org-present.run")
local slides = require("org-present.slides")
local window = require("org-present.window")

local M = {}

local config = configure.merge()
local ns = vim.api.nvim_create_namespace("org_present")
local lift = vim.api.nvim_create_namespace("org_present_picture")

---@class OrgPresentState
---@field slides table[]
---@field index integer
---@field step integer
---@field dir string
---@field started integer
---@field panels table[]
---@field styled table<string, boolean>
---@field outputs table<integer, table<integer, [string, string][]>>
---@field win OrgPresentWindow
---@field notes? OrgPresentWindow
---@field timer uv.uv_timer_t
---@field titles "large"|"text"
---@field math boolean formulas drawn as pictures where they show
local active

local function emit(name, state)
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

local function namespaces()
  return vim.tbl_map(vim.api.nvim_create_namespace, config.output.namespaces)
end

local function panel_at(state, row)
  return vim.iter(state.panels):find(function(p)
    return p.from <= row and row <= p.to
  end)
end

local function paint_output(state, panel)
  local rows = (state.outputs[state.index] or {})[panel.from]
  if not rows or panel.to - panel.from <= 1 then
    return
  end
  state.marks[panel.from] = vim.api.nvim_buf_set_extmark(state.win.buf, ns, panel.to - 2, 0, {
    id = state.marks[panel.from],
    virt_lines = draw.output(
      vim.tbl_map(function(row)
        return { row }
      end, rows),
      panel.w
    ),
    priority = 150,
  })
end

local function restyle(state)
  local buf = state.win.buf
  if not vim.api.nvim_buf_is_valid(buf) then
    return
  end
  for _, id in ipairs(namespaces()) do
    for _, mark in ipairs(vim.api.nvim_buf_get_extmarks(buf, id, 0, -1, { details = true })) do
      local key, details = id .. ":" .. mark[1], mark[4]
      local panel = panel_at(state, mark[2] + 1)
      if panel and details.virt_lines and not state.styled[key] then
        state.styled[key] = true
        vim.api.nvim_buf_set_extmark(buf, id, mark[2], mark[3], {
          id = mark[1],
          priority = details.priority,
          virt_lines = draw.output(details.virt_lines, panel.w),
        })
      end
    end
  end
end

local function watch_output()
  vim.api.nvim_set_decoration_provider(ns, {
    on_win = function(_, _, buf)
      local state = active
      if not (state and buf == state.win.buf) then
        return
      end
      for _, id in ipairs(namespaces()) do
        for _, mark in ipairs(vim.api.nvim_buf_get_extmarks(buf, id, 0, -1, {})) do
          if not state.styled[id .. ":" .. mark[1]] then
            vim.schedule(function()
              restyle(state)
            end)
            return
          end
        end
      end
    end,
  })
end

-- snacks.nvim draws a picture from the column its link starts at, and knows
-- the picture's size only once it has loaded it. Just before it lays the
-- picture out, the link's line becomes blank up to the column that centers
-- the picture, followed by one cell for snacks to hide. A picture alone on
-- its slide also gets blank rows above it, to sit in the middle of the room
-- below the title.
local function center(buf, row, width, win, alone, left)
  return function(placement)
    local snacks = require("snacks")
    local ok, size = pcall(snacks.image.util.fit, placement.img.file, {
      width = placement.opts.max_width,
      height = placement.opts.max_height,
    }, { info = placement.img.info })
    if not ok or not vim.api.nvim_buf_is_valid(buf) then
      return
    end
    local col = left and 0 or draw.indent(size.width, width)
    local line = string.rep(" ", col + 1)
    if vim.api.nvim_buf_get_lines(buf, row - 1, row, false)[1] ~= line then
      vim.bo[buf].modifiable = true
      vim.api.nvim_buf_set_lines(buf, row - 1, row, false, { line })
      vim.bo[buf].modifiable = false
    end
    placement.opts.pos = { row, col }
    placement.opts.range = { row, col, row, col + 1 }
    vim.api.nvim_buf_clear_namespace(buf, lift, 0, -1)
    if alone and row > 1 and vim.api.nvim_win_is_valid(win) then
      local above = vim.api.nvim_win_text_height(win, { end_row = row - 2 }).all
      local rows = draw.indent(size.height, vim.api.nvim_win_get_height(win) - above)
      if rows > 0 then
        local blank = {}
        for i = 1, rows do
          blank[i] = { { "" } }
        end
        vim.api.nvim_buf_set_extmark(buf, lift, row - 1, 0, {
          virt_lines = blank,
          virt_lines_above = true,
        })
      end
    end
  end
end

-- snacks.nvim draws a new picture on a later turn of the event loop. Until
-- then the rows it takes are missing and everything under it jumps up, on
-- every step, so a picture that is ready is drawn at once.
local function place(buf, path, opts)
  local placement = require("snacks").image.placement
  local picture = placement.new(buf, path, opts)
  if picture and placement.update then
    placement.update(picture)
  end
end

local function show(buf, image, width, win, alone)
  local name = vim.fn.fnamemodify(image.path, ":t")
  local ok, snacks = pcall(require, "snacks")
  if not vim.uv.fs_stat(image.path) then
    name = name .. " (not found)"
  elseif config.images and ok and snacks.image and snacks.image.supports(image.path) then
    place(buf, image.path, {
      pos = { image.row, 0 },
      range = { image.row, 0, image.row, image.width },
      conceal = true,
      inline = true,
      max_width = width,
      max_height = math.floor(vim.api.nvim_win_get_height(win) * 0.6),
      on_update_pre = center(buf, image.row, width, win, alone),
    })
    return
  end
  local label = " ▣ " .. name .. " "
  vim.api.nvim_buf_set_extmark(buf, ns, image.row - 1, 0, {
    virt_text = {
      { string.rep(" ", draw.indent(vim.fn.strdisplaywidth(label), width)) },
      { label, "OrgPresentLabel" },
    },
    virt_text_pos = "inline",
    priority = 150,
  })
end

-- Rows of the terminal a title and a heading are tall, drawn large.
local TITLE_ROWS, HEADING_ROWS = 3, 2
-- The cover has the room: its title is taller, and author and date are large too.
local COVER_ROWS, META_ROWS = 4, 2

---@class OrgPresentPen
---@field cell { width: integer, height: integer, scale: number }
---@field font string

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
  }
end

-- What large titles are drawn with, or nil when titles are text: asked
-- for, or the only way here (no pictures, ImageMagick or font).
---@return OrgPresentPen?
local function large(state)
  if not (config.images and state.titles == "large" and lettering.ready()) then
    return nil
  end
  local font = lettering.font(config.title_font)
  return font and { cell = lettering.cell(), font = font } or nil
end

-- The title's lines as pictures, or nil while one is not made yet (it is
-- being made, and redraw runs once it is) or cannot be.
local function title_pictures(title, width, pen, redraw, rows)
  rows = rows or TITLE_ROWS
  local per = math.max(1, math.floor(width / lettering.columns(rows, pen.cell)))
  local files, missing = {}, 0
  for i, text in ipairs(draw.wrap(title, per)) do
    files[i] = lettering.get(letters(text, rows, "OrgPresentBigTitle", pen), redraw)
    missing = missing + (files[i] and 0 or 1)
  end
  return missing == 0 and files or nil
end

-- The cover's author and date as pictures, or nil as for the title.
local function meta_pictures(meta, pen, redraw)
  local files, missing = {}, 0
  for i, text in ipairs(meta) do
    files[i] = lettering.get(letters(text, META_ROWS, "OrgPresentMeta", pen), redraw)
    missing = missing + (files[i] and 0 or 1)
  end
  return missing == 0 and files or nil
end

local function letter(buf, row, path, width, win, rows, left)
  place(buf, path, {
    pos = { row, 0 },
    range = { row, 0, row, #(vim.api.nvim_buf_get_lines(buf, row - 1, row, false)[1] or "") },
    conceal = true,
    inline = true,
    max_width = width,
    max_height = rows,
    on_update_pre = center(buf, row, width, win, false, left),
  })
end

-- What formulas are drawn with, or nil when they are text: asked for, or
-- the only way here (no pictures, LaTeX or ImageMagick).
---@return { cell: { width: integer, height: integer, scale: number }, fg: integer }?
local function formula_pen(state)
  if not (config.images and state.math and latex.ready()) then
    return nil
  end
  local hl = vim.api.nvim_get_hl(0, { name = "OrgPresentMath", link = false })
  local normal = vim.api.nvim_get_hl(0, { name = "OrgPresentNormal", link = false })
  return {
    cell = lettering.cell(),
    fg = hl.fg or normal.fg or 0xffffff,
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
local function formulas(rows, pen, width, redraw, found)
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
        -- One row: snacks.nvim adds the picture's other rows below it.
        out[#out + 1] = vim.fn.nr2char(MARK + #found)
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
local function place_formulas(buf, lines, first, found, lettered)
  for row = first, #lines do
    for at, char in lines[row]:gmatch("()(\244[\128-\143][\128-\191][\128-\191])") do
      local f = found[vim.fn.char2nr(char) - MARK]
      if f and f.inline then
        local col = at - 1
        place(buf, f.path, {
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

local function footer(state)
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
    notes = #slide.notes > 0,
    more = below and above and "↕" or below and "↓" or above and "↑" or nil,
    width = vim.api.nvim_win_get_width(win),
  }))
end

local function notes_lines(slide)
  return #slide.notes > 0 and slide.notes or { "No notes on this slide." }
end

local function clean(buf)
  local ok, snacks = pcall(require, "snacks")
  if ok and snacks.image then
    snacks.image.placement.clean(buf)
  end
  vim.api.nvim_buf_clear_namespace(buf, ns, 0, -1)
  vim.api.nvim_buf_clear_namespace(buf, lift, 0, -1)
  for _, id in ipairs(namespaces()) do
    vim.api.nvim_buf_clear_namespace(buf, id, 0, -1)
  end
end

local function render(state, keep)
  local slide = state.slides[state.index]
  local win = state.win.win
  local view = keep and vim.api.nvim_win_call(win, vim.fn.winsaveview)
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
      if active ~= state or state.index ~= index or not state.win:valid() then
        return
      end
      local view = vim.api.nvim_win_call(state.win.win, vim.fn.winsaveview)
      render(state, not (view.lnum == state.first and view.topline == 1))
    end, 20)
  end
  local pen = large(state)
  local rows = slide.cover and COVER_ROWS or TITLE_ROWS
  local pictures = pen and title_pictures(slide.title, width, pen, redraw, rows)
  local title = draw.heading(slide.title, width)
  local lettered = {}
  local decor, lines = {}, {}
  local function add(chunks)
    lines[#lines + 1] = ""
    decor[#lines] = chunks
  end
  if slide.cover then
    local meta = vim.tbl_filter(function(m)
      return m ~= ""
    end, slide.meta)
    local metas = pictures and #meta > 0 and meta_pictures(meta, pen, redraw) or nil
    local tall = pictures and #pictures * rows or #title
    local height = tall + (#meta > 0 and 1 + (metas and #metas * META_ROWS or #meta) or 0)
    for _ = 1, math.max(0, math.floor((vim.api.nvim_win_get_height(win) - height) / 2)) do
      add()
    end
    if pictures then
      for _, path in ipairs(pictures) do
        add()
        lettered[#lettered + 1] = { row = #lines, path = path, rows = rows }
      end
    else
      for _, row in ipairs(title) do
        add(row)
      end
    end
    if #meta > 0 then
      add()
    end
    for i, m in ipairs(meta) do
      if metas then
        add()
        lettered[#lettered + 1] = { row = #lines, path = metas[i], rows = META_ROWS }
      else
        add({ { draw.centered(m, width), "OrgPresentMeta" } })
      end
    end
  else
    add()
    if pictures then
      for _, path in ipairs(pictures) do
        add()
        lettered[#lettered + 1] = { row = #lines, path = path, rows = rows }
      end
    else
      for _, row in ipairs(title) do
        add(row)
      end
    end
    add()
  end
  local first = slide.cover and 1 or #lines + 1
  local found, regions = {}, {}
  if not slide.cover then
    local rows, written =
      formulas(slide.steps[state.step], formula_pen(state), width - 2, redraw, found)
    local wrapped, placed = draw.reflow(rows, width - 2, written)
    regions = blocks.shift(placed, #lines)
    vim.list_extend(lines, wrapped)
  end
  state.first = math.min(#lines, first)
  local buf = state.win.buf
  state.panels, state.styled, state.stops, state.marks = {}, {}, {}, {}
  clean(buf)
  state.win:set_lines(lines)
  for row, chunks in pairs(decor) do
    vim.api.nvim_buf_set_extmark(
      buf,
      ns,
      row - 1,
      0,
      { virt_text = chunks, virt_text_pos = "inline" }
    )
  end
  if not slide.cover then
    local images
    local widths = {}
    for from, rows in pairs(state.outputs[state.index] or {}) do
      for _, row in ipairs(rows) do
        widths[from] = math.max(widths[from] or 0, vim.fn.strdisplaywidth(row[1]) + 4)
      end
    end
    images, state.panels, state.stops =
      draw.decorate(buf, ns, lines, first, width, state.dir, config.blocks, widths, regions)
    local in_block = {}
    for _, panel in ipairs(state.panels) do
      for row = panel.from, panel.to do
        in_block[row] = true
      end
    end
    for row = first, pen and #lines or 0 do
      local depth, text
      if not in_block[row] then
        depth, text = slides.heading(lines[row])
      end
      local path = depth == config.level + 1
        and text ~= ""
        and lettering.get(letters(text, HEADING_ROWS, "OrgPresentBigHeading", pen), redraw)
      if path then
        vim.api.nvim_buf_clear_namespace(buf, ns, row - 1, row)
        lettered[#lettered + 1] = { row = row, path = path, rows = HEADING_ROWS, left = true }
      end
    end
    local alone = #images == 1
    for row = first, #lines do
      alone = alone and (row == images[1].row or lines[row]:match("^%s*$") ~= nil)
    end
    for _, image in ipairs(images) do
      show(buf, image, width, win, alone)
    end
    place_formulas(buf, lines, first, found, lettered)
    for _, panel in ipairs(state.panels) do
      paint_output(state, panel)
    end
  end
  for _, big in ipairs(lettered) do
    letter(buf, big.row, big.path, width, win, big.rows, big.left)
  end
  vim.wo[win].foldenable = false
  if view then
    vim.api.nvim_win_call(win, function()
      vim.fn.winrestview(view)
    end)
  else
    vim.api.nvim_win_set_cursor(win, { math.min(#lines, first), 0 })
    vim.api.nvim_win_call(win, function()
      vim.fn.winrestview({ topline = 1 })
    end)
    cursor.rest(state)
  end
  if state.notes and state.notes:valid() then
    state.notes:set_lines(notes_lines(slide))
  end
  footer(state)
end

local function hide_ui()
  local saved = {}
  for _, name in ipairs({ "laststatus", "showtabline", "cmdheight" }) do
    saved[name] = vim.o[name]
    vim.o[name] = 0
  end
  return function()
    for name, value in pairs(saved) do
      vim.o[name] = value
    end
  end
end

local function close_keys(close)
  local keys = {}
  for _, lhs in ipairs({ "q", "<Esc>", "?" }) do
    keys[lhs] = { close, desc = "Close" }
  end
  return keys
end

local function help(state)
  local rows = {}
  for _, action in ipairs(configure.actions) do
    rows[#rows + 1] = ("  %-24s %s"):format(table.concat(config.keys[action[1]], " "), action[2])
  end
  local width = 0
  for _, row in ipairs(rows) do
    width = math.max(width, vim.fn.strdisplaywidth(row) + 2)
  end
  window.open({
    width = width,
    height = #rows,
    title = " Keys ",
    zindex = (state.win.opts.zindex or 50) + 10,
    lines = rows,
    bo = { modifiable = false },
    keys = close_keys(function(win)
      win:close()
    end),
  })
end

local function toggle_notes(state)
  if state.notes and state.notes:valid() then
    state.notes:close()
    state.notes = nil
    return
  end
  state.notes = window.open({
    width = vim.api.nvim_win_get_width(state.win.win) - 4,
    height = 6,
    row = vim.o.lines - 10 - config.margin,
    title = " Notes ",
    zindex = (state.win.opts.zindex or 50) + 5,
    enter = false,
    lines = notes_lines(state.slides[state.index]),
    bo = { modifiable = false },
    wo = { wrap = true },
  })
end

local function jump(state, forward)
  local stops = state.stops
  if #stops == 0 then
    return
  end
  local win = state.win.win
  local row = vim.api.nvim_win_get_cursor(win)[1]
  local target
  for k = forward and 1 or #stops, forward and #stops or 1, forward and 1 or -1 do
    local stop = stops[k]
    if forward and stop.row > row or not forward and stop.last < row then
      target = stop
      break
    end
  end
  target = target or stops[forward and 1 or #stops]
  vim.api.nvim_win_set_cursor(win, { target.row, 0 })
  cursor.reveal(state)
  vim.api.nvim_win_call(win, function()
    if target.last > vim.fn.line("w$") then
      vim.cmd("normal! zt")
    end
  end)
end

local function run_block(state)
  local row = vim.api.nvim_win_get_cursor(state.win.win)[1]
  local panel = panel_at(state, row)
  if not panel then
    vim.notify("No code block under the cursor", vim.log.levels.WARN)
    return
  end
  local index, key = state.index, panel.from
  local code =
    table.concat(vim.api.nvim_buf_get_lines(state.win.buf, panel.from, panel.to - 1, false), "\n")
  local runner = run.runners(config.runners)[panel.lang]
  local function show_rows(rows)
    state.outputs[index] = state.outputs[index] or {}
    state.outputs[index][key] = rows
    if active == state and state.index == index then
      render(state, true)
    end
  end
  if not runner then
    show_rows({ { ("No runner for %q"):format(panel.lang), "OrgPresentError" } })
    return
  end
  -- Running it again, clearing it or saving the file drops the result of
  -- the run before: only the token in `runs` is waited for.
  local slot, token = index .. ":" .. key, {}
  state.runs[slot] = token
  local timer, started, tick = vim.uv.new_timer(), vim.uv.hrtime(), 0
  local function stop()
    if not timer:is_closing() then
      timer:stop()
      timer:close()
    end
  end
  local function waiting()
    local seconds = math.floor((vim.uv.hrtime() - started) / 1e9)
    return { { draw.running(tick, seconds), "OrgPresentTime" } }
  end
  show_rows(waiting())
  timer:start(
    100,
    100,
    vim.schedule_wrap(function()
      if timer:is_closing() then
        return
      end
      if state.runs[slot] ~= token or active ~= state then
        stop()
        return
      end
      tick = tick + 1
      state.outputs[index][key] = waiting()
      local drawn = state.index == index
        and vim.iter(state.panels):find(function(p)
          return p.from == key
        end)
      if drawn then
        paint_output(state, drawn)
      end
    end)
  )
  run.exec(runner, code, { dir = state.dir, lang = panel.lang }, function(result)
    stop()
    if state.runs[slot] == token then
      state.runs[slot] = nil
      show_rows(run.lines(result))
    end
  end)
end

---@param opts? OrgPresentConfig
function M.setup(opts)
  config = configure.merge(opts)
  colors.apply(config.highlights)
  vim.api.nvim_create_autocmd("ColorScheme", {
    group = vim.api.nvim_create_augroup("org_present", { clear = true }),
    callback = function()
      colors.apply(config.highlights)
    end,
  })
end

---@return { index: integer, total: integer, step: integer, title: string }?
function M.current()
  local state = active
  if not state then
    return nil
  end
  return {
    index = state.index,
    total = #state.slides,
    step = state.step,
    title = state.slides[state.index].title,
  }
end

function M.run()
  if active then
    run_block(active)
  end
end

-- Have snacks.nvim load a picture before its slide is shown: one it has not
-- seen is drawn a moment late, and the slide jumps as it arrives.
local function load(path)
  if path then
    pcall(function()
      require("snacks").image.image.new(path)
    end)
  end
end

-- Make every slide's large title and headings now, one after another, so
-- that moving to a slide finds them made.
local function prefetch(state)
  local width = vim.api.nvim_win_get_width(state.win.win) - 4
  local formula = formula_pen(state)
  if formula then
    for _, slide in ipairs(state.slides) do
      if not slide.cover then
        formulas(slide.steps[#slide.steps], formula, width - 2, nil, {})
      end
    end
  end
  local pen = large(state)
  if not pen then
    return
  end
  for _, slide in ipairs(state.slides) do
    local made
    if slide.cover then
      made = vim.list_extend(
        title_pictures(slide.title, width, pen, load, COVER_ROWS) or {},
        meta_pictures(
          vim.tbl_filter(function(m)
            return m ~= ""
          end, slide.meta or {}),
          pen,
          load
        ) or {}
      )
    else
      made = title_pictures(slide.title, width, pen, load) or {}
    end
    vim.iter(made):each(load)
    for _, line in ipairs(slide.steps and slide.steps[#slide.steps] or {}) do
      local depth, text = slides.heading(line)
      if depth == config.level + 1 and text ~= "" then
        load(lettering.get(letters(text, HEADING_ROWS, "OrgPresentBigHeading", pen), load))
      end
    end
  end
end

---@param opts? { titles?: "large"|"text" } for this presentation only
-- Removes the pictures of large titles; a presentation going on makes its
-- own again.
---@return integer pictures removed
function M.clear_cache()
  local count = lettering.clear()
  vim.notify(("org-present: removed %d cached picture%s"):format(count, count == 1 and "" or "s"))
  if active and active.win:valid() then
    render(active)
    prefetch(active)
  end
  return count
end

function M.start(opts)
  opts = opts or {}
  if opts.titles ~= nil and opts.titles ~= "large" and opts.titles ~= "text" then
    vim.notify(
      ('org-present: titles must be "large" or "text", not %q'):format(tostring(opts.titles)),
      vim.log.levels.ERROR
    )
    return
  end
  colors.apply(config.highlights)
  local source = vim.api.nvim_get_current_win()
  local source_buf = vim.api.nvim_get_current_buf()
  local name = vim.api.nvim_buf_get_name(0)
  local source_lines = vim.api.nvim_buf_get_lines(0, 0, -1, false)
  local parsed, deck = slides.parse(source_lines, config.level)
  if #parsed == 0 then
    vim.notify(
      ("No slides: a slide is a level-%d headline"):format(config.level),
      vim.log.levels.WARN
    )
    return
  end
  if active then
    active.win:close()
  end
  local row = vim.api.nvim_win_get_cursor(0)[1]
  local state = {
    slides = parsed,
    index = 1,
    step = 1,
    dir = vim.fn.fnamemodify(name, ":p:h"),
    started = vim.uv.hrtime(),
    panels = {},
    styled = {},
    outputs = {},
    runs = {},
    marks = {},
    titles = opts.titles or config.titles,
  }
  -- #+STARTUP: latexpreview / nolatexpreview, as Org mode reads them.
  local function math_on(lines)
    local startup = slides.startup(lines)
    return not startup.nolatexpreview and (startup.latexpreview or config.math)
  end
  state.math = math_on(source_lines)
  state.header = slides.latex_headers(source_lines)
  for i, slide in ipairs(parsed) do
    if slide.row <= row then
      state.index = i
    end
  end

  local function go(index, step)
    state.index = math.max(1, math.min(#state.slides, index))
    local steps = #state.slides[state.index].steps
    state.step = math.max(1, math.min(steps, step == "last" and steps or step or 1))
    render(state)
    emit("OrgPresentSlide", state)
  end
  local actions = {
    next = function()
      if state.step < #state.slides[state.index].steps then
        go(state.index, state.step + 1)
      elseif state.index < #state.slides then
        go(state.index + 1)
      end
    end,
    prev = function()
      if state.step > 1 then
        go(state.index, state.step - 1)
      elseif state.index > 1 then
        go(state.index - 1, "last")
      end
    end,
    first = function()
      go(vim.v.count > 0 and vim.v.count or 1)
    end,
    last = function()
      go(vim.v.count > 0 and vim.v.count or #state.slides)
    end,
    next_block = function()
      jump(state, true)
    end,
    prev_block = function()
      jump(state, false)
    end,
    overview = function()
      cursor.release()
      vim.ui.select(state.slides, {
        prompt = "Slides",
        format_item = function(slide)
          return slide.title
        end,
      }, function(_, index)
        if index then
          go(index)
        elseif active == state then
          cursor.apply(state)
        end
      end)
    end,
    notes = function()
      toggle_notes(state)
    end,
    titles = function()
      state.titles = state.titles == "large" and "text" or "large"
      if state.titles == "large" and not large(state) then
        state.titles = "text"
        vim.notify(
          "Large titles need snacks.nvim, ImageMagick, a font and a terminal that shows pictures",
          vim.log.levels.WARN
        )
        return
      end
      render(state)
      prefetch(state)
    end,
    run = function()
      run_block(state)
    end,
    clear = function()
      state.outputs[state.index] = nil
      state.runs = {}
      render(state, true)
    end,
    edit = function(win)
      local slide = state.slides[state.index]
      win:close()
      vim.api.nvim_set_current_win(source)
      vim.api.nvim_win_set_cursor(source, { slide.row, 0 })
      vim.cmd("normal! zvzz")
    end,
    help = function()
      help(state)
    end,
    quit = function(win)
      win:close()
    end,
  }
  local keys = {}
  for _, action in ipairs(configure.actions) do
    for _, lhs in ipairs(config.keys[action[1]]) do
      keys[lhs] = { actions[action[1]], desc = action[2] }
    end
  end

  local group = vim.api.nvim_create_augroup("org_present_session", { clear = true })
  local restore = hide_ui()
  state.win = window.open({
    width = function()
      return math.min(config.width, vim.o.columns - 4)
    end,
    height = function()
      return math.max(1, vim.o.lines - 2 - 2 * config.margin)
    end,
    backdrop = 15,
    title = { { " " .. (deck or vim.fn.fnamemodify(name, ":t:r")) .. " ", "OrgPresentDeck" } },
    bo = { filetype = "org", buftype = "nofile", modifiable = false },
    wo = {
      signcolumn = "yes:1",
      wrap = false,
      scrolloff = 0,
      cursorline = false,
      foldenable = false,
      conceallevel = 2,
      concealcursor = "nvic",
    },
    keys = keys,
    on_resize = function()
      render(state)
    end,
    on_close = function()
      state.timer:stop()
      state.timer:close()
      if state.notes and state.notes:valid() then
        state.notes:close()
      end
      vim.api.nvim_del_augroup_by_id(group)
      if active == state then
        active = nil
      end
      cursor.release()
      restore()
      emit("OrgPresentLeave", state)
    end,
  })
  active = state
  watch_output()
  cursor.watch(state, group)
  -- Large titles are pictures, their colors drawn into them: a new color
  -- scheme needs new ones.
  vim.api.nvim_create_autocmd("ColorScheme", {
    group = group,
    callback = function()
      colors.apply(config.highlights)
      if state.win:valid() then
        render(state, true)
        prefetch(state)
      end
    end,
  })
  vim.api.nvim_create_autocmd("WinScrolled", {
    group = group,
    pattern = tostring(state.win.win),
    callback = function()
      footer(state)
    end,
  })
  vim.api.nvim_create_autocmd("BufWritePost", {
    group = group,
    buffer = source_buf,
    callback = function()
      local title = state.slides[state.index].title
      local saved = vim.api.nvim_buf_get_lines(source_buf, 0, -1, false)
      state.slides = slides.parse(saved, config.level)
      state.math = math_on(saved)
      state.header = slides.latex_headers(saved)
      if #state.slides == 0 then
        state.win:close()
        return
      end
      for i, slide in ipairs(state.slides) do
        if slide.title == title then
          state.index = i
        end
      end
      state.outputs, state.runs = {}, {}
      go(state.index, state.step)
    end,
  })
  state.timer = vim.uv.new_timer()
  state.timer:start(
    1000,
    1000,
    vim.schedule_wrap(function()
      footer(state)
    end)
  )
  render(state)
  prefetch(state)
  emit("OrgPresentEnter", state)
end

return M
