local blocks = require("org-present.pure.blocks")
local include = require("org-present.pure.include")
local markup = require("org-present.pure.markup")

local M = {}

M.todo = {
  TODO = true,
  DONE = true,
  NEXT = true,
  WAITING = true,
  HOLD = true,
  CANCELLED = true,
  CANCELED = true,
}

local keyword = markup.keyword

local function headline(line)
  local stars, text = line:match("^(%*+)%s+(.-)%s*$")
  if not stars then
    return nil
  end
  local title, tags = text:match("^(.-)%s+(:[%w_@#%%:]+:)$")
  return #stars, title or text, tags or ""
end

local function without_todo(text)
  local word, rest = text:match("^(%u+)%s+(.*)$")
  return word and M.todo[word] and rest or text
end

-- The task keyword a headline starts with, if it has one.
local function task_of(text)
  local word = text:match("^(%u+)%s")
  return word and M.todo[word] and word or nil
end

function M.title(text)
  text = without_todo(text)
    :gsub("%[#%w%]%s*", "")
    :gsub("%s*%[%d*/%d*%]", "")
    :gsub("%s*%[%d*%%%]", "")
    :gsub("%[%[[^%]]+%]%[([^%]]+)%]%]", "%1")
    :gsub("%[%[([^%]]+)%]%]", "%1")
  return vim.trim(markup.plain(text))
end

---@param line string
---@return integer? stars, string? title without keywords, tags or markup, string? the task keyword it had
function M.heading(line)
  local depth, title = headline(line)
  return depth, depth and M.title(title) or nil, depth and task_of(title) or nil
end

local function drawer(lines, from, to)
  local name = lines[from]:match("^%s*:([%w_-]+):%s*$")
  if not name then
    return nil
  end
  for i = from + 1, to do
    if lines[i]:match("^%s*:END:%s*$") then
      return i, name:upper()
    end
  end
end

local function trim(rows)
  while rows[1] and rows[1]:match("^%s*$") do
    table.remove(rows, 1)
  end
  while rows[#rows] and rows[#rows]:match("^%s*$") do
    table.remove(rows)
  end
  return rows
end

local function body(lines, from, to)
  local out, notes, i = {}, {}, from
  -- Org never exports a comment block, and neither does a slide.
  local comments, kept = {}, {}
  for _, region in ipairs(blocks.regions(vim.list_slice(lines, from, to))) do
    for row = region.from, region.to do
      -- What a block shows, drawers and #+KEY: lines among it, is its own.
      local set = region.kind == "comment" and comments or kept
      set[from + row - 1] = true
    end
  end
  while i <= to do
    local last, name
    if not comments[i] and not kept[i] then
      last, name = drawer(lines, i, to)
    end
    if last then
      if name == "NOTES" then
        vim.list_extend(notes, vim.list_slice(lines, i + 1, last - 1))
      end
      i = last
    elseif not comments[i] and (kept[i] or not keyword(lines[i])) then
      out[#out + 1] = lines[i]
    end
    i = i + 1
  end
  return trim(out), trim(vim.tbl_map(vim.trim, notes))
end

-- The indent of a list item at the start of a row, or nil when it is not one.
local function item_indent(row)
  local indent = row:match("^(%s*)[-+]%s") or row:match("^(%s*)%d+[.)]%s")
  return indent and #indent or (row:match("^(%s+)%*%s") and #row:match("^%s+")) or nil
end

---@param rows string[] a slide's text
---@param each? boolean also a step for each item of a list after its first
---@return string[][] each step's rows, a step holding what the ones before it did
function M.steps(rows, each)
  local steps, current = {}, {}
  local regions = blocks.regions(rows)
  local inside, starts = blocks.rows(regions), {}
  for _, region in ipairs(regions) do
    starts[region.from] = region
  end
  local function push(more)
    local rows_now = trim(vim.list_extend(vim.deepcopy(current), more or {}))
    if not vim.deep_equal(rows_now, steps[#steps]) then
      steps[#steps + 1] = rows_now
    end
  end
  -- The indent of the list being read, and how many of its items have come.
  local base, seen = nil, 0
  local i = 1
  while i <= #rows do
    local row = rows[i]
    local region = starts[i]
    local groups = region and not region.open and region.hl and blocks.groups(region.hl) or {}
    if #groups > 1 then
      -- A block that lights its lines a group at a time is shown once per group.
      for g, group in ipairs(groups) do
        local block = vim.list_slice(rows, i, region.to)
        block[1] = block[1]:gsub(":hl%s+%S+", function()
          return ":hl " .. group
        end)
        if g < #groups then
          push(block)
        else
          vim.list_extend(current, block)
        end
      end
      i = region.to
    elseif row:lower():match("^%s*#%+pause%s*$") then
      steps[#steps + 1] = trim(vim.deepcopy(current))
    else
      local indent = each and not inside[i] and item_indent(row)
      if indent then
        base = base and math.min(base, indent) or indent
        if indent == base then
          if seen > 0 then
            push()
          end
          seen = seen + 1
        end
      elseif not inside[i] and not row:match("^%s*$") and #row:match("^%s*") <= (base or 0) then
        base, seen = nil, 0
      end
      current[#current + 1] = row
    end
    i = i + 1
  end
  steps[#steps + 1] = trim(current)
  return steps
end

---@param lines string[]
---@return table<string, true> the words of the file's #+STARTUP lines, lowercase
function M.startup(lines)
  local words = {}
  for _, line in ipairs(lines) do
    local key, value = keyword(line)
    if key == "startup" then
      for word in value:lower():gmatch("%S+") do
        words[word] = true
      end
    end
  end
  return words
end

local minute_units =
  { [""] = true, m = true, min = true, mins = true, minute = true, minutes = true }

---@param lines string[]
---@return integer? seconds the file's `#+DURATION:` asks for: `30` or `30 min` are minutes, `1:30` hours and minutes
function M.duration(lines)
  for _, line in ipairs(lines) do
    local key, value = keyword(line)
    if key == "duration" then
      local hours, minutes = value:match("^(%d+):(%d%d)$")
      if hours then
        return tonumber(hours) * 3600 + tonumber(minutes) * 60
      end
      local number, unit = value:lower():match("^(%d+)%s*(%a*)$")
      if number and tonumber(number) > 0 and minute_units[unit] then
        return tonumber(number) * 60
      end
    end
  end
end

---@param lines string[]
---@return string the file's #+LATEX_HEADER lines, which Org adds to what LaTeX typesets
function M.latex_headers(lines)
  local headers = {}
  for _, line in ipairs(lines) do
    local key, value = keyword(line)
    if key == "latex_header" or key == "latex_header_extra" then
      headers[#headers + 1] = value
    end
  end
  return table.concat(headers, "\n")
end

---@param lines string[]
---@param level? integer
---@param opts? { step_lists?: boolean, dir?: string, read?: fun(path: string): string[]? } step_lists: a step for each item of a list, unless the file says `#+STARTUP: nosteplists`; dir: the folder `#+INCLUDE:` paths are relative to; read: how an included file is read, and without it `#+INCLUDE:` lines stay as they are
function M.parse(lines, level, opts)
  level = level or 1
  local origin
  if opts and opts.dir and opts.read then
    lines, origin = include.expand(lines, opts.dir, opts.read)
  end
  local startup = M.startup(lines)
  local each = startup.steplists or (opts and opts.step_lists and not startup.nosteplists) or false
  local first = #lines + 1
  for i, line in ipairs(lines) do
    if headline(line) then
      first = i
      break
    end
  end
  local meta = {}
  for i = 1, first - 1 do
    local key, value = keyword(lines[i])
    if key == "title" or key == "author" or key == "date" then
      meta[key] = value
    end
  end
  local slides = {}
  if meta.title then
    slides[1] = {
      cover = true,
      title = M.title(meta.title),
      meta = { meta.author, meta.date },
      steps = { {} },
      notes = {},
      row = 1,
    }
  end
  local i = first
  while i <= #lines do
    local depth, title, tags = headline(lines[i])
    local j = i + 1
    while j <= #lines do
      local next_depth = headline(lines[j])
      if next_depth and next_depth <= level then
        break
      end
      j = j + 1
    end
    local commented = without_todo(title):match("^COMMENT%f[%W]")
    if depth == level and not commented and not tags:find(":noexport:", 1, true) then
      local rows, notes = body(lines, i + 1, j - 1)
      slides[#slides + 1] = {
        title = M.title(title),
        task = task_of(title),
        steps = M.steps(rows, each),
        notes = notes,
        row = origin and origin[i] or i,
      }
    end
    i = j
  end
  return slides, meta.title and M.title(meta.title)
end

return M
