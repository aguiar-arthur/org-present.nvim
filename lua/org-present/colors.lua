local M = {}

local function color(name, attr)
  local hl = vim.api.nvim_get_hl(0, { name = name, link = false })
  return hl[attr]
end

local function first(...)
  for i = 1, select("#", ...) do
    local value = select(i, ...)
    if value then
      return value
    end
  end
end

---@param a integer
---@param b integer
---@param t number share of b, from 0 to 1
---@return integer
function M.mix(a, b, t)
  local out = 0
  for shift = 16, 0, -8 do
    local x = math.floor(a / 2 ^ shift) % 256
    local y = math.floor(b / 2 ^ shift) % 256
    out = out * 256 + math.floor(x + (y - x) * t + 0.5)
  end
  return out
end

---@return table<string, vim.api.keyset.highlight>
function M.palette()
  local dark = vim.o.background == "dark"
  local bg = first(color("Normal", "bg"), dark and 0x1e1f29 or 0xffffff)
  local fg = first(color("Normal", "fg"), dark and 0xe0e0e0 or 0x202020)
  local accent = first(color("Title", "fg"), color("Function", "fg"), fg)
  local special = first(color("Special", "fg"), color("Identifier", "fg"), accent)
  local muted = first(color("Comment", "fg"), M.mix(fg, bg, 0.5))
  local ok = first(color("DiagnosticOk", "fg"), color("String", "fg"), fg)
  local err = first(color("DiagnosticError", "fg"), color("ErrorMsg", "fg"), fg)
  local warn = first(color("DiagnosticWarn", "fg"), color("WarningMsg", "fg"), accent)
  local panel = M.mix(bg, 0, dark and 0.25 or 0.06)
  local shadow = M.mix(bg, 0, dark and 0.5 or 0.2)
  local on_bg = { bg = bg }
  return {
    OrgPresentNormal = { fg = fg, bg = bg },
    OrgPresentBorder = { fg = special, bg = bg },
    OrgPresentBackdrop = { bg = M.mix(bg, 0, 0.6) },
    OrgPresentTitle = { fg = bg, bg = accent, bold = true },
    OrgPresentBigTitle = { fg = accent, bg = bg },
    OrgPresentBigHeading = { fg = special, bg = bg },
    OrgPresentShadow = { fg = shadow },
    OrgPresentMeta = { fg = special, italic = true },
    OrgPresentCode = { bg = panel },
    OrgPresentLabel = { fg = bg, bg = special, bold = true },
    OrgPresentDim = { fg = muted, bg = panel },
    OrgPresentOutput = { fg = ok, bg = panel },
    OrgPresentError = { fg = err, bg = panel },
    OrgPresentQuote = { fg = special },
    OrgPresentMath = { fg = fg },
    OrgPresentQuoteText = { fg = fg, italic = true },
    OrgPresentBullet = { fg = accent, bold = true },
    OrgPresentNumber = { fg = accent, bold = true },
    OrgPresentCheck = { fg = ok, bold = true },
    OrgPresentUncheck = { fg = muted },
    OrgPresentLink = { fg = first(color("Underlined", "fg"), special), underline = true },
    OrgPresentTodo = { fg = warn, bold = true },
    OrgPresentTaskDone = { fg = ok, bold = true },
    OrgPresentPriority = { fg = accent },
    OrgPresentTag = { fg = muted },
    OrgPresentTerm = { fg = special, bold = true },
    OrgPresentRule = { fg = muted },
    OrgPresentTableHead = { fg = special, bold = true },
    OrgPresentTableRule = { fg = muted },
    OrgPresentDone = vim.tbl_extend("force", on_bg, { fg = special }),
    OrgPresentLeft = vim.tbl_extend("force", on_bg, { fg = M.mix(bg, fg, 0.2) }),
    OrgPresentCount = vim.tbl_extend("force", on_bg, { fg = accent, bold = true }),
    OrgPresentDeck = vim.tbl_extend("force", on_bg, { fg = muted, italic = true }),
    OrgPresentTime = vim.tbl_extend("force", on_bg, { fg = muted }),
    OrgPresentMore = vim.tbl_extend("force", on_bg, { fg = warn, bold = true }),
    OrgPresentStep = vim.tbl_extend("force", on_bg, { fg = special }),
  }
end

---@param name string
---@return string
function M.group(name)
  if name:match("^OrgPresent") then
    return name
  end
  return "OrgPresent" .. name:gsub("^%l", string.upper):gsub("_(%l)", string.upper)
end

---@param overrides table<string, vim.api.keyset.highlight>
function M.apply(overrides)
  for group, spec in pairs(M.palette()) do
    vim.api.nvim_set_hl(0, group, vim.tbl_extend("force", spec, { default = true }))
  end
  -- Not a color: the group that takes the cursor off a slide.
  vim.api.nvim_set_hl(0, "OrgPresentHiddenCursor", { blend = 100, nocombine = true })
  local named = {}
  for name, spec in pairs(overrides or {}) do
    named[M.group(name)] = true
    vim.api.nvim_set_hl(0, M.group(name), spec)
  end
  -- A large title takes the band's color, whoever set it.
  if not named.OrgPresentBigTitle then
    local band = vim.api.nvim_get_hl(0, { name = "OrgPresentTitle", link = false })
    local normal = vim.api.nvim_get_hl(0, { name = "OrgPresentNormal", link = false })
    vim.api.nvim_set_hl(0, "OrgPresentBigTitle", { fg = band.bg, bg = normal.bg })
  end
end

return M
