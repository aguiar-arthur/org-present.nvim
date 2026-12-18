-- Making the pictures of every slide ahead of time, so that moving to one
-- finds them made.

local cache = require("org-present.machine.cache")
local formulas = require("org-present.screen.formulas")
local page = require("org-present.screen.page")
local pictures = require("org-present.screen.pictures")
local titles = require("org-present.screen.titles")

local M = {}

-- The large title and headings of a slide, made ahead of time.
local function make_titles(state, slide, width, pen)
  local title, meta = titles.slide(slide, width, pen, pictures.load)
  vim.iter(title or {}):each(pictures.load)
  vim.iter(meta or {}):each(pictures.load)
  for _, line in ipairs(slide.steps and slide.steps[#slide.steps] or {}) do
    local text, task = page.large_heading(state.config.level, line)
    if text then
      pictures.load(titles.heading(text, pen, pictures.load, task))
    end
  end
end

-- prefetch, once the window has stopped changing size: dragging it fires
-- a resize for every step, and each asks for new pictures.
function M.soon(state)
  local token = {}
  state.pending.prefetching = token
  vim.defer_fn(function()
    if state.pending.prefetching == token and not state.closed and state.win:valid() then
      M.start(state)
    end
  end, 300)
end

-- Starts making the pictures of every slide: large titles and headings,
-- formulas and diagrams. They are made in the background, a few at a time,
-- from the slide on screen onward and then the ones before it, and a
-- picture the slide being shown needs jumps the line. Moving to a slide
-- finds its pictures made.
function M.start(state)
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
