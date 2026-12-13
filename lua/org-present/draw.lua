local blocks = require("org-present.blocks")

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

function M.wrap(text, width)
  local rows, row = {}, nil
  for word in text:gmatch("%S+") do
    if row and cells(row .. " " .. word) <= width then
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
  -- A quote is prose, not text to keep as written: its lines break too.
  for _, region in ipairs(regions) do
    if region.kind == "quote" and not region.open then
      for row = region.from + 1, region.to - 1 do
        kept[row], quoted[row] = nil, true
      end
    end
  end
  local out, now = {}, {}
  for i, row in ipairs(rows) do
    now[i] = #out + 1
    -- The bar before a quote's line takes two columns.
    local room = quoted[i] and width - 2 or width
    if kept[i] or cells(row) <= room or row:match("^%s*|") then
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

function M.heading(title, width)
  return M.band(M.wrap(title, width - 10), "OrgPresentTitle", width)
end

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
  if o.steps > 1 then
    local marks = {}
    for k = 1, o.steps do
      marks[k] = k <= o.step and "●" or "○"
    end
    local dots = table.concat(marks, " ")
    right[#right + 1] = { " " .. dots .. " ", "OrgPresentStep" }
  end
  right[#right + 1] = { (" %d / %d "):format(o.index, o.total), "OrgPresentCount" }
  local left = { " " .. M.clock(o.elapsed) .. " ", "OrgPresentTime" }
  local used = cells(left[1])
  for _, chunk in ipairs(right) do
    used = used + cells(chunk[1])
  end
  local bar = math.max(0, o.width - 4 - used)
  local done = math.floor(bar * (o.index - 1 + o.step / o.steps) / o.total + 0.5)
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
  target = vim.fn.expand(target)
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
