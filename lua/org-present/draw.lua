local blocks = require("org-present.blocks")
local markup = require("org-present.markup")

local M = {}

local glyphs = { "◆", "◇", "•" }
local boxes = { [" "] = { "☐", "OrgPresentUncheck" }, ["-"] = { "◐", "OrgPresentUncheck" } }
boxes.x = { "✔", "OrgPresentCheck" }
boxes.X = boxes.x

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
---@param regions? OrgPresentRegion[] blocks among the rows, left as written
---@return string[] rows with long ones broken between words
---@return OrgPresentRegion[] regions where they are now
function M.reflow(rows, width, regions)
  regions = regions or blocks.regions(rows)
  local kept = blocks.rows(regions)
  local out, now = {}, {}
  for i, row in ipairs(rows) do
    now[i] = #out + 1
    if kept[i] or cells(row) <= width or row:match("^%s*|") then
      out[#out + 1] = row
    else
      local lead = row:match("^%s*[-+*]%s+") or row:match("^%s*%d+[.)]%s+") or row:match("^%s*")
      local hang = pad(cells(lead))
      for k, part in ipairs(M.wrap(row:sub(#lead + 1), width - cells(lead))) do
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
  if o.more then
    right[#right + 1] = { " " .. o.more .. " ", "OrgPresentMore" }
  end
  if o.notes then
    right[#right + 1] = { " ✎ ", "OrgPresentTime" }
  end
  if o.steps > 1 then
    local dots = string.rep("●", o.step) .. string.rep("○", o.steps - o.step)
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

---@param custom? table<string, fun(block: OrgPresentBlock): boolean?> the `blocks` option
---@param widths? table<integer, integer> a least width for the panel starting at a row
---@param regions? OrgPresentRegion[] the blocks in the lines
function M.decorate(buf, ns, lines, first, width, dir, custom, widths, regions)
  local starts = {}
  for _, region in ipairs(regions or blocks.regions(lines)) do
    if not region.open then
      starts[region.from] = region
    end
  end
  local images, panels, stops = {}, {}, {}
  local function mark(i, col, opts)
    opts.priority = 150
    vim.api.nvim_buf_set_extmark(buf, ns, i - 1, col, opts)
  end
  local function hide(i, col, last)
    if last > col then
      mark(i, col, { end_col = last, conceal = "" })
    end
  end
  local function paint(i, hl)
    if #lines[i] > 0 then
      mark(i, 0, { end_col = #lines[i], hl_group = hl })
    end
  end

  local function panel(from, to, label)
    local widest = 0
    for k = from + 1, to - 1 do
      widest = math.max(widest, cells(lines[k]))
    end
    local w =
      math.min(width - 1, math.max(widest + 4, cells(label) + 6, 24, (widths or {})[from] or 0))
    panels[#panels + 1] = { from = from, to = to, w = w, lang = label }
    hide(from, 0, #lines[from])
    local top = label == "" and {} or { { " " .. label .. " ", "OrgPresentLabel" } }
    top[#top + 1] = { pad(w - (label == "" and 0 or cells(label) + 2)), "OrgPresentCode" }
    mark(from, 0, { virt_text = top, virt_text_pos = "inline" })
    for k = from + 1, to - 1 do
      local line, fill = lines[k], { pad(w - 2 - cells(lines[k])), "OrgPresentCode" }
      if cells(line) > w - 2 then
        hide(k, cut(line, w - 3), #line)
        fill = { "…", "OrgPresentCode" }
      end
      paint(k, "OrgPresentCode")
      mark(k, 0, { virt_text = { { "  ", "OrgPresentCode" } }, virt_text_pos = "inline" })
      mark(k, #line, {
        virt_text = { fill, { "▌", "OrgPresentShadow" } },
        virt_text_pos = "inline",
      })
    end
    hide(to, 0, #lines[to])
    mark(to, 0, {
      virt_text = { { pad(w), "OrgPresentCode" }, { "▌", "OrgPresentShadow" } },
      virt_text_pos = "inline",
      virt_lines = { { { " " }, { string.rep("▀", w - 1) .. "▘", "OrgPresentShadow" } } },
    })
  end

  local function emphasis(i)
    for _, span in ipairs(markup.spans(lines[i])) do
      hide(i, span.first - 1, span.first)
      hide(i, span.last - 1, span.last)
      mark(i, span.first, { end_col = span.last - 1, hl_group = "@org." .. span.kind })
    end
  end

  local function quote(from, to)
    for k = from, to do
      mark(k, 0, { virt_text = { { "▌ ", "OrgPresentQuote" } }, virt_text_pos = "inline" })
      if k == from or k == to then
        hide(k, 0, #lines[k])
      else
        paint(k, "OrgPresentQuoteText")
        emphasis(k)
      end
    end
  end

  local function shape(i, head)
    local line = lines[i]
    local stars = line:match("^(%*%*+)%s")
    local indent, bullet = line:match("^(%s*)([-+*])%s")
    if stars then
      hide(i, 0, #stars + 1)
      mark(i, 0, {
        virt_text = { { glyphs[math.min(#stars - 1, 3)] .. " ", "@org.headline.level" .. #stars } },
        virt_text_pos = "inline",
      })
    elseif bullet then
      mark(i, #indent, {
        virt_text = { { #indent == 0 and "•" or "◦", "OrgPresentBullet" } },
        virt_text_pos = "overlay",
      })
      local before, box = line:match("^(%s*[-+*]%s+)%[([ xX%-])%]")
      if box then
        hide(i, #before, #before + 3)
        mark(i, #before, { virt_text = { boxes[box] }, virt_text_pos = "inline" })
      end
    elseif line:match("^%s*%d+[.)]%s") then
      mark(i, 0, { end_col = #line:match("^%s*%d+[.)]"), hl_group = "OrgPresentNumber" })
    elseif line:match("^%s*|[-+]") then
      paint(i, "OrgPresentTableRule")
      return false
    elseif line:match("^%s*|") then
      if head == nil and (lines[i + 1] or ""):match("^%s*|[-+]") then
        paint(i, "OrgPresentTableHead")
      end
      return head
    end
    return nil
  end

  local i, head = first, nil
  while i <= #lines do
    local line = lines[i]
    local region = starts[i]
    local kind, to = region and region.kind, region and region.to
    local image = M.image(line, dir)
    local own = region and (custom or {})[region.lang ~= "" and region.lang or kind]
    if
      own
      and own({
        buf = buf,
        ns = ns,
        from = i,
        to = to,
        lines = lines,
        width = width,
        kind = kind,
        lang = region.lang,
      })
    then
      stops[#stops + 1] = { row = i, last = to }
      i, head = to, nil
    elseif to then
      stops[#stops + 1] = { row = math.min(i + 1, to), last = to }
      if kind == "quote" then
        quote(i, to)
      else
        local named = (kind == "math" or kind == "diagram") and kind or ""
        panel(i, to, kind == "src" and region.lang or named)
      end
      i, head = to, nil
    elseif image then
      hide(i, 0, #line)
      images[#images + 1] = { row = i, path = image, width = #line }
      stops[#stops + 1] = { row = i, last = i }
      head = nil
    else
      if line:match("^%s*|") and not (lines[i - 1] or ""):match("^%s*|") then
        local last = i
        while (lines[last + 1] or ""):match("^%s*|") do
          last = last + 1
        end
        stops[#stops + 1] = { row = i, last = last }
      end
      emphasis(i)
      head = shape(i, head)
    end
    i = i + 1
  end
  return images, panels, stops
end

return M
