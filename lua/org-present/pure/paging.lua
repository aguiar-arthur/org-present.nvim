-- A slide taller than its window is shown a page at a time, each under the same
-- title. This only decides where a page may end, from the height of each row
-- and the room there is; screen/pages.lua measures the rows and hides the rest.

local M = {}

local function blank(row)
  return row:match("^%s*$") ~= nil
end

-- `# SPLIT` or `#+SPLIT`: the slide goes on in a new page from the next row.
-- The first is an Org comment, which Org's parser takes anywhere; two `#+WORD`
-- lines in a row, as `#+PAUSE` and `#+SPLIT` may be, make it lose the
-- headlines under them.
local function is_split(row)
  local text = row:lower()
  return text:match("^%s*#%s+split%s*$") ~= nil or text:match("^%s*#%+split%s*$") ~= nil
end

local function is_table(row)
  return row:match("^%s*|") ~= nil
end

local function is_heading(row)
  return row:match("^%*+%s") ~= nil
end

-- A picture on a row of its own.
local function is_figure(row)
  return row:match("^%s*%[%[.-%]%]%s*$") ~= nil
end

-- The indent of a list item, or nil when the row is not one.
local function item(row)
  local indent = row:match("^(%s*)[-+]%s") or row:match("^(%s*)%d+[.)]%s")
  return indent and #indent
end

---@param row string
---@return boolean whether it is a `# SPLIT` or `#+SPLIT` line
function M.is_split(row)
  return is_split(row)
end

-- The rows inside a block, after its first.
local function inside_of(regions)
  local inside = {}
  for _, region in ipairs(regions) do
    for row = region.from + 1, region.to do
      inside[row] = true
    end
  end
  return inside
end

---@alias OrgPresentBreak 1|2

-- Where a page may start. A clean break (1) is between things: paragraphs, a
-- block, a table, a picture, a headline, the items of a list. A loose one (2)
-- is between any two rows that are not inside a block or a table, which a
-- paragraph taller than a page falls back on. A row inside a block, or in a
-- table after its first, is neither: they are not cut.
---@param lines string[]
---@param first integer the row the slide's text starts at
---@param regions OrgPresentRegion[]
---@return table<integer, OrgPresentBreak>
function M.breaks(lines, first, regions)
  local inside, begins, ends = {}, {}, {}
  for _, region in ipairs(regions) do
    begins[region.from] = true
    for row = region.from + 1, region.to do
      inside[row] = true
    end
    if not region.open then
      ends[region.to] = true
    end
  end
  local base
  for row = first, #lines do
    local indent = not inside[row] and item(lines[row])
    if indent then
      base = base and math.min(base, indent) or indent
    end
  end
  local out, last = {}, nil
  for row = first, #lines do
    local text = lines[row]
    if not blank(text) and not is_split(text) then
      local before = lines[row - 1]
      local cuttable = row > first and not inside[row] and not (is_table(text) and is_table(before))
      if cuttable then
        local clean = blank(before)
          or begins[row]
          or ends[row - 1]
          or is_heading(text)
          or is_table(text) ~= is_table(before)
          or is_figure(text)
          or is_figure(before)
          or (base ~= nil and item(text) == base)
        -- A headline stays with what it heads.
        if last and is_heading(lines[last]) and not is_heading(text) then
          clean = false
        end
        out[row] = clean and 1 or 2
      end
      last = row
    end
  end
  return out
end

-- The first and last rows of each page: as many rows as fit in `room`, cut
-- at the last clean break that fits, or the last loose one when there is none.
-- A `#+SPLIT` line ends a page wherever it is, and is on none. A thing taller
-- than the room stays whole, to be scrolled.
---@param lines string[]
---@param first integer the row the slide's text starts at
---@param regions OrgPresentRegion[]
---@param heights table<integer, integer> screen rows of each row of the text
---@param room integer screen rows a page can have
---@return { from: integer, to: integer }[] pages, never none
function M.pages(lines, first, regions, heights, room)
  local breaks, inside = M.breaks(lines, first, regions), inside_of(regions)
  local pages, start, used, clean, loose = {}, first, 0, nil, nil
  local row = first
  while row <= #lines do
    if is_split(lines[row]) and not inside[row] then
      -- Asked for: the page ends here whatever room is left.
      if row > start then
        pages[#pages + 1] = { from = start, to = row - 1 }
      end
      start, used, clean, loose = row + 1, 0, nil, nil
      row = row + 1
    else
      if row > start and breaks[row] then
        if breaks[row] == 1 then
          clean = row
        else
          loose = row
        end
      end
      used = used + (heights[row] or 1)
      local at = used > room and row > start and (clean or loose)
      if at then
        pages[#pages + 1] = { from = start, to = at - 1 }
        start, used, clean, loose = at, 0, nil, nil
        row = at
      else
        row = row + 1
      end
    end
  end
  if start <= #lines then
    pages[#pages + 1] = { from = start, to = #lines }
  end
  for _, page in ipairs(pages) do
    while page.from < page.to and blank(lines[page.from]) do
      page.from = page.from + 1
    end
    while page.to > page.from and blank(lines[page.to]) do
      page.to = page.to - 1
    end
  end
  -- A page of nothing but blank rows, between two splits, is no page.
  pages = vim.tbl_filter(function(page)
    return not (page.from == page.to and blank(lines[page.from]))
  end, pages)
  if #pages == 0 then
    pages[1] = { from = first, to = #lines }
  end
  return pages
end

return M
