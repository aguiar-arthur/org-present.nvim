-- A presentation, from :OrgPresent to its end: what it holds, its window and
-- what it watches.

local actions = require("org-present.actions")
local colors = require("org-present.colors")
local cursor = require("org-present.cursor")
local outputs = require("org-present.outputs")
local render = require("org-present.render")
local slides = require("org-present.slides")
local ui = require("org-present.ui")
local window = require("org-present.window")

local M = {}

---@class OrgPresentState
---@field config OrgPresentConfig the options this presentation started with
---@field slides table[]
---@field index integer
---@field step integer
---@field dir string the deck's folder
---@field source integer the window the presentation started from
---@field source_buf integer the deck
---@field started integer
---@field panels table[]
---@field styled table<string, boolean>
---@field outputs table<integer, table<integer, [string, string][]>>
---@field runs table<string, table> the run waited for, by slide and block
---@field marks table<integer, integer> the output drawn under a panel
---@field win OrgPresentWindow
---@field notes? OrgPresentWindow
---@field timer uv.uv_timer_t
---@field titles "large"|"text"
---@field math boolean formulas drawn as pictures where they show
---@field header string the file's #+LATEX_HEADER lines
---@field duration? integer seconds the file's #+DURATION asks the talk to take
---@field closed? boolean
---@field revealing? table the step being scrolled to its end, to tell it from an older one
---@field prefetching? table the latest wish for pictures ahead of time, to tell it from older ones

-- What the file says of itself, read again whenever it is saved.
local function read(state, lines)
  -- #+STARTUP: latexpreview / nolatexpreview, as Org mode reads them.
  local startup = slides.startup(lines)
  state.math = not startup.nolatexpreview and (startup.latexpreview or state.config.math)
  state.header = slides.latex_headers(lines)
  state.duration = slides.duration(lines)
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
      render.prefetch_soon(state)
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
end

local function watch(state, group)
  outputs.watch(state)
  cursor.watch(state, group)
  -- Large titles are pictures, their colors drawn into them: a new color
  -- scheme needs new ones.
  vim.api.nvim_create_autocmd("ColorScheme", {
    group = group,
    callback = function()
      colors.apply(state.config.highlights)
      if state.win:valid() then
        render.render(state, "keep")
        render.prefetch(state)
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
---@param previous? OrgPresentState the presentation this one replaces
---@param opened fun(state: OrgPresentState) told before anything is drawn
function M.start(config, opts, previous, opened)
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
  local lines = vim.api.nvim_buf_get_lines(0, 0, -1, false)
  local parsed, deck = slides.parse(lines, config.level, {
    step_lists = config.step_lists,
    dir = vim.fn.fnamemodify(name, ":p:h"),
  })
  if #parsed == 0 then
    vim.notify(
      ("No slides: a slide is a level-%d headline"):format(config.level),
      vim.log.levels.WARN
    )
    return
  end
  if previous and not previous.closed then
    previous.win:close()
  end
  local row = vim.api.nvim_win_get_cursor(0)[1]
  local state = {
    config = config,
    slides = parsed,
    index = 1,
    step = 1,
    dir = vim.fn.fnamemodify(name, ":p:h"),
    source = source,
    source_buf = source_buf,
    started = vim.uv.hrtime(),
    panels = {},
    styled = {},
    outputs = {},
    runs = {},
    marks = {},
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
  opened(state)
  watch(state, group)
  render.render(state)
  render.prefetch(state)
  render.emit("OrgPresentEnter", state)
end

return M
