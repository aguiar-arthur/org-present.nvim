---@class OrgPresentWindowOpts
---@field width integer|fun(): integer
---@field height integer|fun(): integer
---@field row? integer|fun(): integer
---@field title? string|[string, string][]
---@field zindex? integer
---@field enter? boolean
---@field backdrop? boolean an opaque shade behind it, over the whole editor
---@field lines? string[]
---@field bo? table<string, any>
---@field wo? table<string, any>
---@field keys? table<string, { [1]: fun(win: OrgPresentWindow), desc: string }>
---@field on_close? fun(win: OrgPresentWindow)
---@field on_resize? fun(win: OrgPresentWindow)

---@class OrgPresentWindow
---@field opts OrgPresentWindowOpts
---@field buf integer
---@field win integer
---@field shade? integer
---@field closed? boolean
local Window = {}
Window.__index = Window

local M = {}

M.winhighlight = table.concat({
  "Normal:OrgPresentNormal",
  "NormalFloat:OrgPresentNormal",
  "SignColumn:OrgPresentNormal",
  "EndOfBuffer:OrgPresentNormal",
  "FloatBorder:OrgPresentBorder",
  "FloatTitle:OrgPresentDeck",
  "FloatFooter:OrgPresentBorder",
}, ",")

local function value(v)
  return type(v) == "function" and v() or v
end

function Window:config()
  local width, height = value(self.opts.width), value(self.opts.height)
  return {
    relative = "editor",
    width = width,
    height = height,
    row = value(self.opts.row) or math.max(0, math.floor((vim.o.lines - height - 2) / 2)),
    col = math.max(0, math.floor((vim.o.columns - width - 2) / 2)),
  }
end

function Window:valid()
  return self.win ~= nil and vim.api.nvim_win_is_valid(self.win)
end

function Window:layout()
  if self.shade and vim.api.nvim_win_is_valid(self.shade) then
    vim.api.nvim_win_set_config(self.shade, {
      relative = "editor",
      row = 0,
      col = 0,
      width = vim.o.columns,
      height = vim.o.lines,
    })
  end
  if self:valid() then
    vim.api.nvim_win_set_config(self.win, self:config())
  end
end

---@param chunks [string, string][]
function Window:footer(chunks)
  if self:valid() then
    vim.api.nvim_win_set_config(self.win, { footer = chunks, footer_pos = "center" })
  end
end

---@param lines string[]
function Window:set_lines(lines)
  vim.bo[self.buf].modifiable = true
  vim.api.nvim_buf_set_lines(self.buf, 0, -1, false, lines)
  vim.bo[self.buf].modifiable = false
end

function Window:close()
  if self.closed then
    return
  end
  self.closed = true
  pcall(vim.api.nvim_del_augroup_by_id, self.group)
  for _, win in ipairs({ self.win, self.shade }) do
    if win and vim.api.nvim_win_is_valid(win) then
      vim.api.nvim_win_close(win, true)
    end
  end
  if self.opts.on_close then
    self.opts.on_close(self)
  end
end

---@param opts OrgPresentWindowOpts
---@return OrgPresentWindow
function M.open(opts)
  local self = setmetatable({ opts = opts }, Window)
  local zindex = opts.zindex or 50
  self.buf = vim.api.nvim_create_buf(false, true)
  vim.bo[self.buf].bufhidden = "wipe"
  -- Before the options: a plugin the filetype attaches would see the lines as a
  -- change, and answer it a moment later, even once it is detached.
  self:set_lines(opts.lines or {})
  for name, v in pairs(opts.bo or {}) do
    vim.bo[self.buf][name] = v
  end
  if opts.backdrop then
    local shade = vim.api.nvim_create_buf(false, true)
    vim.bo[shade].bufhidden = "wipe"
    self.shade = vim.api.nvim_open_win(shade, false, {
      relative = "editor",
      row = 0,
      col = 0,
      width = vim.o.columns,
      height = vim.o.lines,
      style = "minimal",
      border = "none",
      focusable = false,
      zindex = zindex - 1,
    })
    vim.wo[self.shade].winhighlight = "Normal:OrgPresentBackdrop"
    -- Opaque, whatever 'winblend' the user has set for floats.
    vim.wo[self.shade].winblend = 0
  end
  local config = vim.tbl_extend("force", self:config(), {
    style = "minimal",
    border = "rounded",
    zindex = zindex,
    title = opts.title,
    title_pos = opts.title and "center" or nil,
  })
  self.win = vim.api.nvim_open_win(self.buf, opts.enter ~= false, config)
  vim.wo[self.win].winhighlight = M.winhighlight
  for name, v in pairs(opts.wo or {}) do
    vim.wo[self.win][name] = v
  end
  for lhs, key in pairs(opts.keys or {}) do
    vim.keymap.set("n", lhs, function()
      key[1](self)
    end, { buffer = self.buf, nowait = true, silent = true, desc = key.desc })
  end
  self.group = vim.api.nvim_create_augroup("org_present_window_" .. self.win, { clear = true })
  vim.api.nvim_create_autocmd("WinClosed", {
    group = self.group,
    pattern = { tostring(self.win), self.shade and tostring(self.shade) or nil },
    callback = function()
      vim.schedule(function()
        self:close()
      end)
    end,
  })
  vim.api.nvim_create_autocmd("VimResized", {
    group = self.group,
    callback = function()
      self:layout()
      if opts.on_resize then
        opts.on_resize(self)
      end
    end,
  })
  return self
end

return M
