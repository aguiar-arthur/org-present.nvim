-- The plugin's public side: setup, and the presentation going on.

local highlights = require("org-present.screen.highlights")
local configure = require("org-present.pure.config")
local exec = require("org-present.presentation.exec")
local inscribe = require("org-present.machine.inscribe")
local prefetch = require("org-present.screen.prefetch")
local render = require("org-present.screen.render")
local session = require("org-present.presentation.session")
local tables = require("org-present.screen.tables")

local M = {}

local config = configure.merge()

---@param opts? OrgPresentConfig
function M.setup(opts)
  config = configure.merge(opts)
  highlights.apply(config.highlights)
  vim.api.nvim_create_autocmd("ColorScheme", {
    group = vim.api.nvim_create_augroup("org_present", { clear = true }),
    callback = function()
      highlights.apply(config.highlights)
    end,
  })
  if config.tables then
    vim.api.nvim_create_autocmd("FileType", {
      group = vim.api.nvim_create_augroup("org_present_tables_ft", { clear = true }),
      pattern = "org",
      callback = function(ev)
        -- A slide's buffer is `org` too, and draws its own tables.
        if vim.bo[ev.buf].buftype == "" then
          tables.attach(ev.buf, config.highlights)
        end
      end,
    })
  end
end

-- Tables drawn as grids while an Org buffer is edited, but for the one the
-- cursor is in.
---@param action? "on"|"off"|"toggle" for the current buffer (default "toggle")
function M.tables(action)
  action = action or "toggle"
  local on = action == "on" or (action == "toggle" and not tables.is_attached())
  if on then
    tables.attach(nil, config.highlights)
  else
    tables.detach()
  end
end

---@param opts? { titles?: "large"|"text" } for this presentation only
function M.start(opts)
  session.start(config, opts or {})
end

---@return { index: integer, total: integer, step: integer, title: string }?
function M.current()
  local state = session.current()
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
  local state = session.current()
  if state then
    exec.block(state)
  end
end

-- Removes the pictures of large titles; a presentation going on makes its
-- own again.
---@return integer pictures removed
function M.clear_cache()
  local count = inscribe.clear()
  vim.notify(("org-present: removed %d cached picture%s"):format(count, count == 1 and "" or "s"))
  local state = session.current()
  if state and state.win:valid() then
    render.render(state)
    prefetch.start(state)
  end
  return count
end

return M
