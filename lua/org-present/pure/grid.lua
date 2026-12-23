-- A table's rows as a grid of virtual text: borders, cells that break into
-- lines, columns that shrink to fit.

local cells_of = require("org-present.pure.cells")
local markup = require("org-present.pure.markup")

local cells, pad, cut = cells_of.cells, cells_of.pad, cells_of.cut

local M = {}

-- The cells of a table row, trimmed: `| a | b |` gives { "a", "b" }.
local function split(line)
  local body = line:match("^%s*|(.*)$")
  local out = {}
  for text in (body .. "|"):gmatch("([^|]*)|") do
    out[#out + 1] = vim.trim(markup.pretty(text))
  end
  if body:match("|%s*$") then
    out[#out] = nil
  end
  return out
end

-- Org's own rule for a number: it decides the column's alignment.
local function numeric(text)
  local bare = text:gsub("%s+", "")
  return bare:match("^[<>]?[-+^.0-9]*[0-9][-+^.0-9eEdDx()%%]*$") ~= nil
end

-- What an alignment row says, by column: `<l>`, `<r>`, `<c>`, a width (`<10>`),
-- or both (`<r10>`). Nil when the row holds anything else.
local function cookies(row)
  local out, any = {}, false
  for c, text in ipairs(row) do
    if text ~= "" then
      local side, width = text:match("^<([lrc]?)(%d*)>$")
      if not side or (side == "" and width == "") then
        return nil
      end
      out[c] = { side = side ~= "" and side or nil, width = tonumber(width) }
      any = true
    end
  end
  return any and out or nil
end

-- A cell's text as pieces, each with its highlight: emphasis kept, markers gone.
local function pieces(text, head)
  local base = head and "OrgPresentTableHead" or nil
  local out, from = {}, 1
  for _, span in ipairs(markup.spans(text)) do
    if span.first > from then
      out[#out + 1] = { text:sub(from, span.first - 1), base }
    end
    local emphasis = "@org." .. span.kind
    out[#out + 1] = {
      text:sub(span.first + 1, span.last - 1),
      base and { base, emphasis } or emphasis,
    }
    from = span.last + 1
  end
  if from <= #text then
    out[#out + 1] = { text:sub(from), base }
  end
  return out
end

-- Pieces broken into lines of `width` columns at the spaces between words. A
-- word wider than a line is cut, since nothing else would make it fit.
local function broken(parts, width)
  local lines, line, used, gap = {}, {}, 0, false
  local function flush()
    lines[#lines + 1] = line
    line, used = {}, 0
  end
  local function place(word, hl)
    local space = gap and used > 0 and 1 or 0
    if used > 0 and used + space + cells(word) > width then
      flush()
      space = 0
    end
    while cells(word) > width do
      -- At least one character, or a wide one in a narrow column would never end.
      local n = math.max(cut(word, width), vim.fn.byteidx(word, 1))
      line[#line + 1] = { word:sub(1, n), hl }
      flush()
      word = word:sub(n + 1)
    end
    if space == 1 then
      line[#line + 1] = { " " }
      used = used + 1
    end
    line[#line + 1] = { word, hl }
    used = used + cells(word)
  end
  for _, part in ipairs(parts) do
    local text, at = part[1], 1
    while at <= #text do
      local first, last = text:find("%S+", at)
      if not first then
        break
      end
      gap = gap or first > at
      place(text:sub(first, last), part[2])
      gap = false
      at = last + 1
    end
    gap = gap or text:match("%s$") ~= nil
  end
  flush()
  return lines
end

-- A line of chunks padded to `width` columns on the side `align` says.
local function aligned(chunks, width, align)
  local used = 0
  for _, chunk in ipairs(chunks) do
    used = used + cells(chunk[1])
  end
  local gap = width - used
  if align == "r" then
    table.insert(chunks, 1, { pad(gap) })
  elseif align == "c" then
    table.insert(chunks, 1, { pad(math.floor(gap / 2)) })
    chunks[#chunks + 1] = { pad(gap - math.floor(gap / 2)) }
  else
    chunks[#chunks + 1] = { pad(gap) }
  end
  return chunks
end

-- A cell's text as lines of chunks, each `width` columns wide: broken at the
-- spaces, or, when its column has a width of its own (`<10>`), cut as Org does.
local function cell(text, width, align, head, cuts)
  local plain = markup.plain(text)
  if cuts and cells(plain) > width then
    local base = head and "OrgPresentTableHead" or nil
    return { aligned({ { plain:sub(1, cut(plain, width - 1)) .. "…", base } }, width, align) }
  end
  return vim.tbl_map(function(line)
    return aligned(line, width, align)
  end, broken(pieces(text, head), width))
end

-- A table's lines read as rows: the cells of each, whether it is a rule, which
-- are alignment rows (`hidden`, drawn as nothing), what their cookies say of
-- each column (`said`), the most columns and the row of the first rule.
---@param lines string[]
local function read(lines)
  local rows, ncols, first_rule = {}, 1, nil
  local said, hidden = {}, {}
  for i, line in ipairs(lines) do
    local is_rule = line:match("^%s*|[-+]") ~= nil
    rows[i] = { rule = is_rule, cells = is_rule and {} or split(line) }
    local row_cookies = not is_rule and cookies(rows[i].cells)
    if row_cookies then
      hidden[i] = true
      for c, cookie in pairs(row_cookies) do
        said[c] = vim.tbl_extend("force", said[c] or {}, cookie)
      end
    else
      ncols = math.max(ncols, #rows[i].cells)
    end
    first_rule = first_rule or (is_rule and i or nil)
  end
  return rows, ncols, first_rule, said, hidden
end

-- Each column's width, the widest of its cells unless a cookie cuts it, and its
-- side: a cookie's, or right when half of its cells are numbers. Also the
-- width of its longest word, which it keeps while it can, and whether it has
-- a width of its own, which cuts a cell instead of breaking it.
local function columns(rows, ncols, said, hidden)
  local widths, align, floors, cuts = {}, {}, {}, {}
  for c = 1, ncols do
    local widest, count, numbers, longest = 1, 0, 0, 1
    for i, row in ipairs(rows) do
      local text = hidden[i] and "" or row.cells[c] or ""
      widest = math.max(widest, cells(markup.plain(text)))
      for word in markup.plain(text):gmatch("%S+") do
        longest = math.max(longest, cells(word))
      end
      if text ~= "" then
        count = count + 1
        numbers = numbers + (numeric(text) and 1 or 0)
      end
    end
    local cookie = said[c] or {}
    cuts[c] = cookie.width ~= nil and cookie.width > 0
    widths[c] = cuts[c] and math.min(widest, cookie.width) or widest
    floors[c] = math.min(widths[c], longest)
    align[c] = cookie.side or (count > 0 and numbers / count >= 0.5 and "r" or "l")
  end
  return widths, align, floors, cuts
end

-- Takes a column off the widest, one cell at a time, until the grid is no
-- wider than `width`. A column keeps its longest word while another can give
-- up cells; only then do words give way, down to three cells.
local function shrink(widths, indent, width, floors)
  local function total()
    local sum = cells(indent) + 1
    for _, w in ipairs(widths) do
      sum = sum + w + 3
    end
    return sum
  end
  local function take(floor)
    while total() > width do
      local at
      for c, w in ipairs(widths) do
        if w > floor(c) and (not at or w > widths[at]) then
          at = c
        end
      end
      if not at then
        return
      end
      widths[at] = widths[at] - 1
    end
  end
  take(function(c)
    return math.max(3, floors[c])
  end)
  take(function()
    return 3
  end)
end

-- A table's rows as chunks of virtual text, drawn as a grid in place of the
-- `| a | b |` that is written. Columns take the width of their widest cell and
-- shrink, the widest first, until the grid fits in `width`; the text of a cell
-- that no longer fits goes on to more lines.
---@param lines string[] the rows of one table
---@param width integer columns the grid can use
---@return { top: table[], rows: table[][], extra: table<integer, table[][]>, bottom: table[], hidden: table<integer, true> } rows holds the first line of each line written, extra the lines a row breaks into after its first; hidden says which are alignment rows, drawn as nothing
function M.grid(lines, width)
  local indent = lines[1]:match("^%s*")
  local rows, ncols, first_rule, said, hidden = read(lines)
  local widths, align, floors, cuts = columns(rows, ncols, said, hidden)
  shrink(widths, indent, width, floors)

  local line_hl = "OrgPresentTableRule"
  local function border(left, mid, last)
    local parts = {}
    for c, w in ipairs(widths) do
      parts[c] = string.rep("─", w + 2)
    end
    return { { indent .. left .. table.concat(parts, mid) .. last, line_hl } }
  end
  local grid = {
    top = border("┌", "┬", "┐"),
    rows = {},
    extra = {},
    bottom = border("└", "┴", "┘"),
    hidden = hidden,
  }
  for i, row in ipairs(rows) do
    if hidden[i] then
      grid.rows[i] = {}
    elseif row.rule then
      grid.rows[i] = border("├", "┼", "┤")
    else
      local head = first_rule ~= nil and i < first_rule
      local texts, tall = {}, 1
      for c, w in ipairs(widths) do
        texts[c] = cell(row.cells[c] or "", w, align[c], head, cuts[c])
        tall = math.max(tall, #texts[c])
      end
      for n = 1, tall do
        local out = { { indent .. "│", line_hl } }
        for c, w in ipairs(widths) do
          out[#out + 1] = { " " }
          vim.list_extend(out, texts[c][n] or { { pad(w) } })
          out[#out + 1] = { " " }
          out[#out + 1] = { "│", line_hl }
        end
        if n == 1 then
          grid.rows[i] = out
        else
          grid.extra[i] = grid.extra[i] or {}
          table.insert(grid.extra[i], out)
        end
      end
    end
  end
  return grid
end

return M
