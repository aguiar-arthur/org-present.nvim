-- Puts a slide's dress in the buffer: the marks decorate.lua planned, and, for
-- a block the `blocks` option draws itself, what it draws.

local decorate = require("org-present.pure.decorate")

local M = {}

-- Whether the `blocks` option drew the block itself.
---@param custom? table<string, fun(block: OrgPresentBlock): boolean?>
---@param region OrgPresentRegion
local function own(custom, buf, ns, plan, region)
  local draw_own = (custom or {})[region.lang ~= "" and region.lang or region.kind]
  return draw_own
    and draw_own({
      buf = buf,
      ns = ns,
      from = region.from,
      to = region.to,
      lines = plan.lines,
      width = plan.width,
      kind = region.kind,
      lang = region.lang,
    })
end

---@param first integer the row the slide's text starts at
---@param width integer columns the slide can use
---@param dir string the deck's folder, for picture links
---@param custom? table<string, fun(block: OrgPresentBlock): boolean?> the `blocks` option
---@param widths? table<integer, integer> a least width for the panel starting at a row
---@param regions? OrgPresentRegion[] the blocks in the lines
---@return { row: integer, path: string, width: integer }[] images
---@return { from: integer, to: integer, w: integer, lang: string }[] panels
---@return { row: integer, last: integer }[] stops where Tab goes
function M.apply(buf, ns, lines, first, width, dir, custom, widths, regions)
  local plan = decorate.plan(lines, first, width, dir, widths, regions)
  local images, panels, stops = {}, {}, {}
  for _, step in ipairs(plan.steps) do
    if step.block and own(custom, buf, ns, plan, step.block) then
      stops[#stops + 1] = step.claimed
    else
      for _, mark in ipairs(step.marks) do
        vim.api.nvim_buf_set_extmark(buf, ns, mark[1] - 1, mark[2], mark[3])
      end
      stops[#stops + 1] = step.stop
      panels[#panels + 1] = step.panel
    end
    images[#images + 1] = step.image
  end
  return images, panels, stops
end

return M
