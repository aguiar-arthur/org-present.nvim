-- The plugin's public side: setup, and the presentation going on.

local colors = require("org-present.colors")
local configure = require("org-present.config")
local exec = require("org-present.exec")
local lettering = require("org-present.lettering")
local render = require("org-present.render")
local session = require("org-present.session")

local M = {}

local config = configure.merge()

---@type OrgPresentState?
local active

-- The presentation going on, or nil.
local function presenting()
  return active and not active.closed and active or nil
end

---@param opts? OrgPresentConfig
function M.setup(opts)
  config = configure.merge(opts)
  colors.apply(config.highlights)
  vim.api.nvim_create_autocmd("ColorScheme", {
    group = vim.api.nvim_create_augroup("org_present", { clear = true }),
    callback = function()
      colors.apply(config.highlights)
    end,
  })
end

---@param opts? { titles?: "large"|"text" } for this presentation only
function M.start(opts)
  session.start(config, opts or {}, active, function(state)
    active = state
  end)
end

---@return { index: integer, total: integer, step: integer, title: string }?
function M.current()
  local state = presenting()
  if not state then
    return nil
  end
  return {
    index = state.index,
    total = #state.slides,
    step = state.step,
    title = state.slides[state.index].title,
  }
end

function M.run()
  local state = presenting()
  if state then
    exec.block(state)
  end
end

-- Removes the pictures of large titles; a presentation going on makes its
-- own again.
---@return integer pictures removed
function M.clear_cache()
  local count = lettering.clear()
  vim.notify(("org-present: removed %d cached picture%s"):format(count, count == 1 and "" or "s"))
  local state = presenting()
  if state and state.win:valid() then
    render.render(state)
    render.prefetch(state)
  end
  return count
end

return M
