local blocks = require("org-present.pure.blocks")
local cells_of = require("org-present.pure.cells")
local markup = require("org-present.pure.markup")

local cells, pad, cut = cells_of.cells, cells_of.pad, cells_of.cut

local M = {}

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

-- The lines of what a program printed, without its colors.
local function printed(text)
  return vim.split((text:gsub("\27%[[%d;]*m", ""):gsub("\r\n", "\n")), "\n", { trimempty = true })
end

---@param text string what a program has printed so far
---@param most integer
---@return [string, string][] rows its last lines, as `result` gives them
function M.latest(text, most)
  local lines = printed(text)
  return vim.tbl_map(function(line)
    return { line, "OrgPresentOutput" }
  end, vim.list_slice(lines, math.max(1, #lines - most + 1)))
end

-- What a command printed, as the rows a block shows under its code: its
-- output, then its errors in the color of an error, or a mark when it printed
-- nothing.
---@param result OrgPresentResult
---@return [string, string][] rows, each a text and the highlight group it is drawn in
function M.result(result)
  local rows = {}
  local function add(text, hl)
    for _, line in ipairs(printed(text)) do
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
