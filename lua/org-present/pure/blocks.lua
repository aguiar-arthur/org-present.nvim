-- The one place that knows how Org fences a block, from #+begin_x to #+end_x.
-- Everything else is told where blocks are, as regions of rows.

local M = {}

---@class OrgPresentRegion
---@field from integer row of its first line, 1-based
---@field to integer row of its last
---@field kind string `src`, `quote`, `example`, …, lowercase; or `math`, `diagram`
---@field lang string the language of a src block, or ""
---@field open? boolean it has no #+end: it is left as written, up to the last row
---@field hl? string the lines to light, as `:hl` gives them on the #+begin line: `1,3-4;6`

---@param lines string[]
---@return OrgPresentRegion[] in the order they start
function M.regions(lines)
  local regions, i = {}, 1
  while i <= #lines do
    local kind, lang = lines[i]:lower():match("^%s*#%+begin_(%w+)%s*(%S*)")
    if kind then
      local to
      for j = i + 1, #lines do
        if lines[j]:lower():match("^%s*#%+end_" .. kind .. "%f[%W]") then
          to = j
          break
        end
      end
      regions[#regions + 1] = {
        from = i,
        to = to or #lines,
        kind = kind,
        lang = kind == "src" and lang or "",
        open = not to or nil,
        hl = lines[i]:match("%s:hl%s+(%S+)"),
      }
      i = to or i
    end
    i = i + 1
  end
  return regions
end

-- The lines a `:hl` names, one group at a time: in `1,3-4;6` the groups are
-- `1,3-4` and `6`, and a block with several is shown a group per step.
---@param spec string
---@return string[]
function M.groups(spec)
  return vim.split(spec, ";", { plain = true, trimempty = true })
end

---@param group string one group of a `:hl`, such as `1,3-4`
---@return table<integer, true> the lines in it, counted from the block's first line of text
function M.focus(group)
  local set = {}
  for item in group:gmatch("[^,]+") do
    local first, last = item:match("^(%d+)%-(%d+)$")
    first, last = tonumber(first), tonumber(last)
    if first and last then
      for n = first, math.min(last, first + 10000) do
        set[n] = true
      end
    elseif item:match("^%d+$") then
      set[tonumber(item)] = true
    end
  end
  return set
end

---@param regions OrgPresentRegion[]
---@return table<integer, true> the rows inside any of them, fences included
function M.rows(regions)
  local rows = {}
  for _, region in ipairs(regions) do
    for row = region.from, region.to do
      rows[row] = true
    end
  end
  return rows
end

-- Org keeps a line of a src or example block that starts with `*` or `#+` from
-- being read as a headline or a keyword by putting a comma before it, and one
-- more for each comma it already had: `,* x` is shown as `* x`, `,,* x` as `,* x`.
local function unescaped(row)
  local indent, commas, rest = row:match("^(%s*)(,+)(%*.*)$")
  if not indent then
    indent, commas, rest = row:match("^(%s*)(,+)(#%+.*)$")
  end
  return indent and indent .. commas:sub(2) .. rest or row
end

---@param rows string[]
---@param regions OrgPresentRegion[] the blocks in `rows`
---@return string[] rows with the escape taken off the lines of src and example blocks
function M.unescape(rows, regions)
  local out = vim.list_slice(rows)
  for _, region in ipairs(regions) do
    if (region.kind == "src" or region.kind == "example") and not region.open then
      for row = region.from + 1, region.to - 1 do
        out[row] = unescaped(rows[row])
      end
    end
  end
  return out
end

---@param regions OrgPresentRegion[]
---@param by integer rows added above them
---@return OrgPresentRegion[]
function M.shift(regions, by)
  return vim.tbl_map(function(region)
    return vim.tbl_extend("force", region, { from = region.from + by, to = region.to + by })
  end, regions)
end

return M
