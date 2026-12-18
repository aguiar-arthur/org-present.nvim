-- A slide taller than its window, shown a page at a time under its own title:
-- measures the rows of the slide once it is drawn, asks pure/paging.lua where
-- the pages end, and hides the rows of the other pages. They stay in the
-- buffer, so every row keeps its number, and the page shown can still be
-- scrolled when one thing in it is taller than the window.

local formulas = require("org-present.screen.formulas")
local paging = require("org-present.pure.paging")

local M = {}

local ns = vim.api.nvim_create_namespace("org_present")

-- Rows a page leaves free at the bottom of a window, so that what it shows
-- does not sit against the border.
local AIR = 3

-- The screen rows of each row of the text, and of what is above it: marks that
-- add rows count, and so do the pictures that will take their rows later.
local function measure(state, page, first, images)
  local win = state.win.win
  local extra = formulas.tall(page.lines, first, page.found)
  for _, big in ipairs(page.lettered) do
    extra[big.row] = big.rows
  end
  for _, image in ipairs(images) do
    extra[image.row] = state.tall[image.path]
  end
  local function height(row)
    local rows = vim.api.nvim_win_text_height(win, { start_row = row - 1, end_row = row - 1 }).all
    return rows + math.max(0, (extra[row] or 1) - 1)
  end
  local above, heights, total = 0, {}, 0
  for row = 1, first - 1 do
    above = above + height(row)
  end
  for row = first, #page.lines do
    heights[row] = height(row)
    total = total + heights[row]
  end
  return heights, above, total
end

---Splits the slide just drawn into pages, and hides all but the one `state.part` says.
---@param images { row: integer, path: string }[] the pictures in the text
---@return { from: integer, to: integer } the rows of the page shown
function M.fit(state, page, first, images)
  local buf, win = state.win.buf, state.win.win
  local heights, above, total = measure(state, page, first, images)
  local room = math.max(1, vim.api.nvim_win_get_height(win) - above)
  local regions = page.regions or {}
  local pages = paging.pages(page.lines, first, regions, heights, room)
  if #pages > 1 then
    pages = paging.pages(page.lines, first, regions, heights, math.max(1, room - AIR))
  end
  state.view.text = first
  state.view.parts = pages
  state.view.spare = room - total
  if state.part == 0 then
    local row = first + state.grown
    state.part = #pages
    for k, page_k in ipairs(pages) do
      if row <= page_k.to then
        state.part = k
        break
      end
    end
  end
  state.part = math.max(1, math.min(state.part, #pages))
  if #pages == 1 then
    return { from = first, to = #page.lines }
  end
  local part = pages[state.part]
  state.view.part, state.view.first = part, part.from
  for row = first, #page.lines do
    if row < part.from or row > part.to then
      vim.api.nvim_buf_set_extmark(buf, ns, row - 1, 0, { conceal_lines = "" })
    end
  end
  return part
end

---@return boolean whether a row of the slide is on the page shown
function M.shows(state, row)
  local part = state.view.part
  return not part or row < state.view.text or (row >= part.from and row <= part.to)
end

return M
