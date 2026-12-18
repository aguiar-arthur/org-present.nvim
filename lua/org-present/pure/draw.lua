local blocks = require("org-present.pure.blocks")
local markup = require("org-present.pure.markup")

local M = {}

---@return integer columns a text takes
local function cells(text)
  return vim.fn.strdisplaywidth(text)
end

local function pad(n)
  return string.rep(" ", math.max(0, n))
end

local function cut(text, limit)
  local used, byte = 0, 0
  for char in text:gmatch("[%z\1-\127\194-\244][\128-\191]*") do
    used = used + cells(char)
    if used > limit then
      return byte
    end
    byte = byte + #char
  end
  return #text
end

M.cells, M.pad, M.cut = cells, pad, cut

function M.clock(seconds)
  local h, m, s = math.floor(seconds / 3600), math.floor(seconds / 60) % 60, seconds % 60
  return h > 0 and ("%d:%02d:%02d"):format(h, m, s) or ("%02d:%02d"):format(m, s)
end

-- The words of a text. A link is one word, whatever spaces its description has.
local function words(text)
  local masked, from = {}, 1
  for _, link in ipairs(markup.links(text)) do
    masked[#masked + 1] = text:sub(from, link.first - 1)
    masked[#masked + 1] = text:sub(link.first, link.last):gsub(" ", "\1")
    from = link.last + 1
  end
  masked[#masked + 1] = text:sub(from)
  local out = {}
  for word in table.concat(masked):gmatch("%S+") do
    out[#out + 1] = word:gsub("\1", " ")
  end
  return out
end

-- Columns a text takes on the slide: a link shows only its text, and a
-- symbol is the one character it stands for.
local function shown(text)
  return cells(markup.pretty(text))
end

function M.wrap(text, width)
  local rows, row = {}, nil
  for _, word in ipairs(words(text)) do
    if row and shown(row .. " " .. word) <= width then
      row = row .. " " .. word
    else
      rows[#rows + 1] = row
      row = word
    end
  end
  rows[#rows + 1] = row
  return rows
end

---@param rows string[]
---@param width integer
---@param regions? OrgPresentRegion[] blocks among the rows, left as written but for quotes
---@return string[] rows with long ones broken between words
---@return OrgPresentRegion[] regions where they are now
function M.reflow(rows, width, regions)
  regions = regions or blocks.regions(rows)
  local kept, quoted = blocks.rows(regions), {}
  -- A quote or a centered block is prose, not text to keep as written: its
  -- lines break too.
  for _, region in ipairs(regions) do
    if (region.kind == "quote" or region.kind == "center") and not region.open then
      for row = region.from + 1, region.to - 1 do
        kept[row], quoted[row] = nil, region.kind == "quote"
      end
    end
  end
  local out, now = {}, {}
  for i, row in ipairs(rows) do
    now[i] = #out + 1
    -- The bar before a quote's line takes two columns.
    local room = quoted[i] and width - 2 or width
    if kept[i] or shown(row) <= room or row:match("^%s*|") then
      out[#out + 1] = row
    else
      local lead = row:match("^%s*[-+*]%s+") or row:match("^%s*%d+[.)]%s+") or row:match("^%s*")
      local hang = pad(cells(lead))
      for k, part in ipairs(M.wrap(row:sub(#lead + 1), room - cells(lead))) do
        out[#out + 1] = (k == 1 and lead or hang) .. part
      end
    end
  end
  return out,
    vim.tbl_map(function(region)
      return vim.tbl_extend("force", region, { from = now[region.from], to = now[region.to] })
    end, regions)
end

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

---@param wide integer columns of what is centered
---@param width integer columns it is centered in
---@return integer columns to its left
function M.indent(wide, width)
  return math.max(0, math.floor((width - wide) / 2))
end

function M.centered(text, width)
  return pad(M.indent(cells(text), width)) .. text
end

function M.band(rows, hl, width)
  local inner = 0
  for _, row in ipairs(rows) do
    inner = math.max(inner, cells(row))
  end
  local w = inner + 6
  local left = pad(math.floor((width - w - 1) / 2))
  local lines = { "" }
  vim.list_extend(lines, rows)
  lines[#lines + 1] = ""
  local out = {}
  for k, text in ipairs(lines) do
    local gap = w - cells(text)
    local before = math.floor(gap / 2)
    out[k] = {
      { left },
      { pad(before) .. text .. pad(gap - before), hl },
      { k == 1 and " " or "▌", "OrgPresentShadow" },
    }
  end
  out[#out + 1] = { { left .. " " }, { string.rep("▀", w - 1) .. "▘", "OrgPresentShadow" } }
  return out
end

-- Marks that the font large titles are drawn in has: ✔ and ☐ are in none of
-- the ones that were tried.
local task_marks = { DONE = "✓", CANCELLED = "✗", CANCELED = "✗" }

---@param title string
---@param task? string the TODO keyword the slide's headline had
---@return string the title, led by a mark of the task's state when it is one
function M.task_title(title, task)
  return task and ((task_marks[task] or "○") .. " " .. title) or title
end

---@param task? string a TODO keyword
---@return "open"|"done"|"off"|nil
function M.task_state(task)
  if not task then
    return nil
  end
  return task_marks[task] == "✓" and "done" or task_marks[task] and "off" or "open"
end

function M.heading(title, width)
  return M.band(M.wrap(title, width - 10), "OrgPresentTitle", width)
end

---@param o { index: integer, total: integer, step: integer, steps: integer, elapsed: integer, duration?: integer, width: integer, notes?: boolean, pending?: integer, more?: string, part?: integer, parts?: integer }
function M.footer(o)
  local right = {}
  if o.pending and o.pending > 0 then
    right[#right + 1] = { (" ◌ %d "):format(o.pending), "OrgPresentTime" }
  end
  if o.more then
    right[#right + 1] = { " " .. o.more .. " ", "OrgPresentMore" }
  end
  if o.notes then
    right[#right + 1] = { " ✎ ", "OrgPresentTime" }
  end
  if o.parts and o.parts > 1 then
    right[#right + 1] = { (" ▤ %d/%d "):format(o.part, o.parts), "OrgPresentStep" }
  end
  if o.steps > 1 then
    local marks = {}
    for k = 1, o.steps do
      marks[k] = k <= o.step and "●" or "○"
    end
    local dots = table.concat(marks, " ")
    right[#right + 1] = { " " .. dots .. " ", "OrgPresentStep" }
  end
  right[#right + 1] = { (" %d / %d "):format(o.index, o.total), "OrgPresentCount" }
  local progress = (o.index - 1 + o.step / o.steps) / o.total
  local left = { " " .. M.clock(o.elapsed) .. " ", "OrgPresentTime" }
  if o.duration then
    -- Late: the time is up, or more of it has gone than of the talk.
    local late = o.elapsed > o.duration or o.elapsed / o.duration > progress + 0.1
    left = {
      (" %s / %s "):format(M.clock(o.elapsed), M.clock(o.duration)),
      late and "OrgPresentMore" or "OrgPresentTime",
    }
  end
  local used = cells(left[1])
  for _, chunk in ipairs(right) do
    used = used + cells(chunk[1])
  end
  local bar = math.max(0, o.width - 4 - used)
  local done = math.floor(bar * progress + 0.5)
  local out = {
    left,
    { " " .. string.rep("━", done), "OrgPresentDone" },
    { string.rep("─", bar - done) .. " ", "OrgPresentLeft" },
  }
  return vim.list_extend(out, right)
end

local pictures = { png = true, jpg = true, jpeg = true, gif = true, webp = true }

function M.image(line, dir)
  local target = line:match("^%s*%[%[([^%]]+)%]%]%s*$")
    or line:match("^%s*%[%[([^%]]+)%]%[[^%]]*%]%]%s*$")
  target = target and target:gsub("^file:", "")
  if not (target and pictures[(target:match("%.(%w+)$") or ""):lower()]) then
    return nil
  end
  target = vim.fs.normalize(target)
  return target:sub(1, 1) == "/" and target or vim.fs.normalize(dir .. "/" .. target)
end

local frames = { "⠋", "⠙", "⠹", "⠸", "⠼", "⠴", "⠦", "⠧", "⠇", "⠏" }

---@param tick integer
---@param seconds integer since the program started
---@return string what a block shows while it runs
function M.running(tick, seconds)
  local text = frames[tick % #frames + 1] .. " running"
  return seconds > 0 and ("%s %ds"):format(text, seconds) or text
end

-- What a command printed, as the rows a block shows under its code: its
-- output, then its errors in the color of an error, or a mark when it printed
-- nothing.
---@param result OrgPresentResult
---@return [string, string][] rows, each a text and the highlight group it is drawn in
function M.result(result)
  local rows = {}
  local function add(text, hl)
    for _, line in ipairs(vim.split((text:gsub("\27%[[%d;]*m", "")), "\n", { trimempty = true })) do
      rows[#rows + 1] = { line, hl }
    end
  end
  add(result.stdout or "", "OrgPresentOutput")
  add(result.stderr or "", result.code == 0 and "OrgPresentOutput" or "OrgPresentError")
  if #rows == 0 then
    rows[1] = {
      result.code == 0 and "✓" or ("exit " .. result.code),
      result.code == 0 and "OrgPresentOutput" or "OrgPresentError",
    }
  end
  return rows
end

function M.output(rows, w)
  local out = {}
  for _, row in ipairs(rows) do
    local text, hl = "", nil
    for _, chunk in ipairs(row) do
      text = text .. chunk[1]
      hl = hl or chunk[2]
    end
    out[#out + 1] = { text = text, hl = hl }
  end
  while out[#out] and out[#out].text:match("^%s*$") do
    table.remove(out)
  end
  -- A row of air, so that what a program printed does not read as its code.
  if #out > 0 then
    table.insert(out, 1, { text = "" })
  end
  return vim.tbl_map(function(row)
    local text = row.text
    if cells(text) > w - 2 then
      text = text:sub(1, cut(text, w - 3)) .. "…"
    end
    return {
      { "  ", "OrgPresentCode" },
      { text, row.hl },
      { pad(w - 2 - cells(text)), "OrgPresentCode" },
      { "▌", "OrgPresentShadow" },
    }
  end, out)
end

return M
