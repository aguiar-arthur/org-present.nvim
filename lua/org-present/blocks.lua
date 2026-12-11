-- The one place that knows how Org fences a block, from #+begin_x to #+end_x.
-- Everything else is told where blocks are, as regions of rows.

local M = {}

---@class OrgPresentRegion
---@field from integer row of its first line, 1-based
---@field to integer row of its last
---@field kind string `src`, `quote`, `example`, …, lowercase; or `math`, `diagram`
---@field lang string the language of a src block, or ""
---@field open? boolean it has no #+end: it is left as written, up to the last row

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
      }
      i = to or i
    end
    i = i + 1
  end
  return regions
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

---@param regions OrgPresentRegion[]
---@param by integer rows added above them
---@return OrgPresentRegion[]
function M.shift(regions, by)
  return vim.tbl_map(function(region)
    return vim.tbl_extend("force", region, { from = region.from + by, to = region.to + by })
  end, regions)
end

return M
