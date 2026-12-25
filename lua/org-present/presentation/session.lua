-- A presentation, from :OrgPresent to its end: what it holds, its window and
-- what it watches.

local actions = require("org-present.presentation.actions")
local highlights = require("org-present.screen.highlights")
local cursor = require("org-present.screen.cursor")
local files = require("org-present.machine.files")
local outputs = require("org-present.screen.outputs")
local prefetch = require("org-present.screen.prefetch")
local render = require("org-present.screen.render")
local slides = require("org-present.pure.slides")
local ui = require("org-present.screen.ui")
local window = require("org-present.screen.window")

local M = {}

---@class OrgPresentState
---@field config OrgPresentConfig the options this presentation started with
---@field slides table[]
---@field index integer
---@field step integer
---@field part integer the page of the step shown, when the slide is taller than the window
---@field grown? integer rows the step before had, while the page of a step is chosen
---@field tall table<string, integer> the rows each picture takes, once it is known
---@field dir string the deck's folder
---@field source integer the window the presentation started from
---@field source_buf integer the deck
---@field started integer
---@field view OrgPresentView what was found in the slide drawn last
---@field pending OrgPresentPending the latest wish of each thing that waits
---@field outputs table<integer, table<integer, [string, string][]>>
---@field runs table<string, table> the run waited for, by slide and block
---@field win OrgPresentWindow
---@field notes? OrgPresentWindow
---@field timer uv.uv_timer_t
---@field titles "large"|"text"
---@field math boolean formulas drawn as pictures where they show
---@field header string the file's #+LATEX_HEADER lines
---@field duration? integer seconds the file's #+DURATION asks the talk to take
---@field closed? boolean
---@field moved? boolean whether the cursor has been moved since the slide was drawn
---@field home? integer[] where the cursor was left, `{ row, col }`

---@class OrgPresentView
---@field first integer the row the cursor rests at: where the page shown starts
---@field text integer the row the slide's text starts at
---@field parts { from: integer, to: integer }[] the pages the slide is cut into
---@field part? { from: integer, to: integer } the page shown, when there is more than one
---@field spare integer the rows the window has left under the slide
---@field panels { from: integer, to: integer, w: integer, lang: string }[] the code blocks
---@field stops { row: integer, last: integer }[] where Tab goes
---@field styled table<string, boolean> the output of other plugins restyled already
---@field marks table<integer, integer> the output drawn under a panel, by its first row

-- Each is a token: the work that holds the latest one is the one that goes on.
---@class OrgPresentPending
---@field revealing? table the step being scrolled to its end
---@field redraw? boolean the slide is to be drawn again, as pictures became ready
---@field prefetching? table the pictures wanted ahead of time

-- The presentation going on, or the last one: it is told apart by `closed`.
---@type OrgPresentState?
local active

---@return OrgPresentState? the presentation going on
function M.current()
  return active and not active.closed and active or nil
end

-- What the file says of itself, read again whenever it is saved.
local function read(state, lines)
  -- #+STARTUP: latexpreview / nolatexpreview, as Org mode reads them.
  local startup = slides.startup(lines)
  state.math = not startup.nolatexpreview and (startup.latexpreview or state.config.math)
  state.header = slides.latex_headers(lines)
  state.duration = slides.duration(lines)
end

-- nvim-orgmode's `org_startup_indented` puts inline text before the rows under a
-- headline. A slide is laid out without it, and the virtual lines of a panel or
-- a table would stay behind while their rows move.
local function unindent(buf)
  local indent = package.loaded["orgmode.ui.virtual_indent"]
  if indent and vim.b[buf].org_indent_mode then
    indent:new(buf):detach()
  end
end

local function open(state, name, deck, group, restore)
  local config = state.config
  state.win = window.open({
    width = function()
      return math.min(config.width, vim.o.columns - 4)
    end,
    height = function()
      return math.max(1, vim.o.lines - 2 - 2 * config.margin)
    end,
    backdrop = true,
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
    keys = actions.keys(state),
    on_resize = function()
      render.render(state)
      prefetch.soon(state)
    end,
    on_close = function()
      state.timer:stop()
      state.timer:close()
      if state.notes and state.notes:valid() then
        state.notes:close()
      end
      vim.api.nvim_del_augroup_by_id(group)
      state.closed = true
      cursor.release()
      restore()
      render.emit("OrgPresentLeave", state)
    end,
  })
  -- A slide is dressed with extmarks. A syntax file that conceals text, as Org's
  -- does for LaTeX, would show its own character over what the marks hide:
  -- `---` is drawn as an em dash on the rule row of a table.
  vim.bo[state.win.buf].syntax = "OFF"
  unindent(state.win.buf)
end

local function watch(state, group)
  outputs.watch(state)
  cursor.watch(state, group)
  -- Large titles are pictures, their colors drawn into them: a new color
  -- scheme needs new ones.
  vim.api.nvim_create_autocmd("ColorScheme", {
    group = group,
    callback = function()
      highlights.apply(state.config.highlights)
      if state.win:valid() then
        render.render(state, "keep")
        prefetch.start(state)
      end
    end,
  })
  vim.api.nvim_create_autocmd("WinScrolled", {
    group = group,
    pattern = tostring(state.win.win),
    callback = function()
      render.footer(state)
    end,
  })
  vim.api.nvim_create_autocmd("BufWritePost", {
    group = group,
    buffer = state.source_buf,
    callback = function()
      local title = state.slides[state.index].title
      local saved = vim.api.nvim_buf_get_lines(state.source_buf, 0, -1, false)
      state.slides = slides.parse(saved, state.config.level, {
        step_lists = state.config.step_lists,
        dir = state.dir,
        read = files.lines,
      })
      read(state, saved)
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
      render.go(state, state.index, state.step)
    end,
  })
  state.timer = vim.uv.new_timer()
  state.timer:start(
    1000,
    1000,
    vim.schedule_wrap(function()
      render.footer(state)
    end)
  )
end

---Presents the current buffer, from the slide under the cursor.
---@param config OrgPresentConfig
---@param opts { titles?: "large"|"text" }
function M.start(config, opts)
  if opts.titles ~= nil and opts.titles ~= "large" and opts.titles ~= "text" then
    vim.notify(
      ('org-present: titles must be "large" or "text", not %q'):format(tostring(opts.titles)),
      vim.log.levels.ERROR
    )
    return
  end
  highlights.apply(config.highlights)
  local source = vim.api.nvim_get_current_win()
  local source_buf = vim.api.nvim_get_current_buf()
  local name = vim.api.nvim_buf_get_name(0)
  local lines = vim.api.nvim_buf_get_lines(0, 0, -1, false)
  local parsed, deck = slides.parse(lines, config.level, {
    step_lists = config.step_lists,
    dir = vim.fn.fnamemodify(name, ":p:h"),
    read = files.lines,
  })
  if #parsed == 0 then
    vim.notify(
      ("No slides: a slide is a level-%d headline"):format(config.level),
      vim.log.levels.WARN
    )
    return
  end
  if M.current() then
    active.win:close()
  end
  local row = vim.api.nvim_win_get_cursor(0)[1]
  local state = {
    config = config,
    slides = parsed,
    index = 1,
    step = 1,
    part = 1,
    tall = {},
    dir = vim.fn.fnamemodify(name, ":p:h"),
    source = source,
    source_buf = source_buf,
    started = vim.uv.hrtime(),
    view = {
      first = 1,
      text = 1,
      parts = {},
      spare = 0,
      panels = {},
      styled = {},
      stops = {},
      marks = {},
    },
    pending = {},
    outputs = {},
    runs = {},
    titles = opts.titles or config.titles,
  }
  read(state, lines)
  for i, slide in ipairs(parsed) do
    if slide.row <= row then
      state.index = i
    end
  end
  local group = vim.api.nvim_create_augroup("org_present_session", { clear = true })
  open(state, name, deck, group, ui.hide())
  active = state
  watch(state, group)
  render.render(state)
  prefetch.start(state)
  render.emit("OrgPresentEnter", state)
end

return M
