-- :checkhealth org-present: what is there, and what a slide loses without
-- what is not. Nothing here is required: a missing program only turns a
-- picture into text.

local M = {}

---@class OrgPresentHealthEnv
---@field has fun(feature: string): boolean
---@field executable fun(name: string): boolean
---@field snacks fun(): table? the snacks.nvim module, nil without it
---@field module fun(name: string): boolean whether a Lua module can be loaded
---@field font fun(): string? the font large titles are drawn in

---@return OrgPresentHealthEnv
local function real()
  return {
    has = function(feature)
      return vim.fn.has(feature) == 1
    end,
    executable = function(name)
      return vim.fn.executable(name) == 1
    end,
    snacks = function()
      local ok, snacks = pcall(require, "snacks")
      return ok and snacks or nil
    end,
    module = function(name)
      return pcall(require, name)
    end,
    font = function()
      return require("org-present.lettering").font("")
    end,
  }
end

---@alias OrgPresentHealthItem { level: "ok"|"warn"|"error", text: string, advice?: string[] }

-- What is found, in the order it is reported.
---@param env? OrgPresentHealthEnv
---@return table<string, OrgPresentHealthItem[]> by section, in `sections`
function M.report(env)
  env = env or real()
  local out = {}
  local function add(section, level, text, advice)
    out[section] = out[section] or {}
    table.insert(out[section], { level = level, text = text, advice = advice })
  end
  local function program(section, name, what, advice)
    if env.executable(name) then
      add(section, "ok", ("`%s` found"):format(name))
    else
      add(section, "warn", ("`%s` not found: %s"):format(name, what), { advice })
    end
  end

  if env.has("nvim-0.11") then
    add("Neovim", "ok", "Neovim 0.11 or newer")
  else
    add("Neovim", "error", "Neovim 0.11 or newer is required", { "Update Neovim" })
  end

  local snacks = env.snacks()
  local pictures = false
  if not snacks then
    add("Pictures", "warn", "snacks.nvim not found: pictures show as a label with their name", {
      "Install folke/snacks.nvim and enable its `image` module",
    })
  elseif type(snacks.image) ~= "table" or type(snacks.image.supports_terminal) ~= "function" then
    add("Pictures", "warn", "snacks.nvim has no `image` module", {
      "Update snacks.nvim and set `image = { enabled = true }`",
    })
  elseif not snacks.image.supports_terminal() then
    add("Pictures", "warn", "this terminal does not speak the kitty graphics protocol", {
      "Use Ghostty, kitty or WezTerm for pictures, large titles and formulas",
      "Elsewhere a slide shows labels and text instead, and everything else works",
    })
  else
    pictures = true
    add("Pictures", "ok", "snacks.nvim can show pictures in this terminal")
  end

  program("Large titles", "magick", "titles and headings stay text", "brew install imagemagick")
  program(
    "Large titles",
    "fc-match",
    "a font given by name cannot be found",
    "brew install fontconfig"
  )
  if env.executable("magick") and env.executable("fc-match") then
    if env.font() then
      add("Large titles", "ok", "a font for large titles is found")
    else
      add("Large titles", "warn", "no font for large titles is found", {
        "Set `title_font` to a font file, or to a name `fc-match` knows",
      })
    end
  end

  local engine = env.executable("pdflatex") or env.executable("tectonic")
  if engine then
    add("Math and diagrams", "ok", "a TeX engine is found (`pdflatex` or `tectonic`)")
  else
    add(
      "Math and diagrams",
      "warn",
      "no TeX engine: formulas are text and diagrams show their source",
      { "Install MacTeX or TeX Live (`pdflatex`), or `tectonic`" }
    )
  end
  program(
    "Math and diagrams",
    "gs",
    "ImageMagick cannot read LaTeX's PDF",
    "brew install ghostscript"
  )
  if pictures and engine and env.executable("magick") and env.executable("gs") then
    add("Math and diagrams", "ok", "formulas and diagrams can be drawn as pictures")
  end

  if env.module("orgmode") then
    add("Optional", "ok", "nvim-orgmode is installed: Org text is colored by its parser")
  else
    add("Optional", "info", "nvim-orgmode is not installed: Org text on a slide is not colored")
  end
  if env.module("sniprun") then
    add("Optional", "ok", "sniprun is installed: its output is drawn under a block")
  end
  return out
end

M.sections = {
  "Neovim",
  "Pictures",
  "Large titles",
  "Math and diagrams",
  "Optional",
}

function M.check()
  local found = M.report()
  vim.health.start("org-present")
  for _, section in ipairs(M.sections) do
    for _, item in ipairs(found[section] or {}) do
      local text = section .. ": " .. item.text
      if item.level == "info" then
        vim.health.info(text)
      else
        vim.health[item.level](text, item.advice)
      end
    end
  end
end

return M
