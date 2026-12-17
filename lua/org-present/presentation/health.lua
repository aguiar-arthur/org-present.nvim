-- :checkhealth org-present: what is there, and what a slide loses without
-- what is not. Nothing here is required: a missing program only turns a
-- picture into text.

local images = require("org-present.machine.images")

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
      return require("org-present.machine.inscribe").font("")
    end,
  }
end

---@alias OrgPresentHealthItem { level: "ok"|"warn"|"error", text: string, advice?: string[] }

-- What a section is reported with: the environment, and how to add to the report.
---@class OrgPresentReport
---@field env OrgPresentHealthEnv
---@field add fun(section: string, level: string, text: string, advice?: string[])
---@field program fun(section: string, name: string, what: string, advice: string)

---@param report OrgPresentReport
local function neovim(report)
  if report.env.has("nvim-0.11") then
    report.add("Neovim", "ok", "Neovim 0.11 or newer")
  else
    report.add("Neovim", "error", "Neovim 0.11 or newer is required", { "Update Neovim" })
  end
end

---@param report OrgPresentReport
---@return boolean whether pictures can be shown
local function pictures(report)
  local state = images.snacks_state(report.env.snacks())
  if state == "missing" then
    report.add(
      "Pictures",
      "warn",
      "snacks.nvim not found: pictures show as a label with their name",
      {
        "Install folke/snacks.nvim and enable its `image` module",
      }
    )
  elseif state == "no_image" then
    report.add("Pictures", "warn", "snacks.nvim has no `image` module", {
      "Update snacks.nvim and set `image = { enabled = true }`",
    })
  elseif state == "no_terminal" then
    report.add("Pictures", "warn", "this terminal does not speak the kitty graphics protocol", {
      "Use Ghostty, kitty or WezTerm for pictures, large titles and formulas",
      "Elsewhere a slide shows labels and text instead, and everything else works",
    })
  else
    report.add("Pictures", "ok", "snacks.nvim can show pictures in this terminal")
  end
  return state == "ok"
end

---@param report OrgPresentReport
local function titles(report)
  report.program(
    "Large titles",
    "magick",
    "titles and headings stay text",
    "brew install imagemagick"
  )
  report.program(
    "Large titles",
    "fc-match",
    "a font given by name cannot be found",
    "brew install fontconfig"
  )
  if report.env.executable("magick") and report.env.executable("fc-match") then
    if report.env.font() then
      report.add("Large titles", "ok", "a font for large titles is found")
    else
      report.add("Large titles", "warn", "no font for large titles is found", {
        "Set `title_font` to a font file, or to a name `fc-match` knows",
      })
    end
  end
end

---@param report OrgPresentReport
---@param shows boolean whether pictures can be shown
local function formulas(report, shows)
  local env = report.env
  local engine = env.executable("pdflatex") or env.executable("tectonic")
  if engine then
    report.add("Math and diagrams", "ok", "a TeX engine is found (`pdflatex` or `tectonic`)")
  else
    report.add(
      "Math and diagrams",
      "warn",
      "no TeX engine: formulas are text and diagrams show their source",
      { "Install MacTeX or TeX Live (`pdflatex`), or `tectonic`" }
    )
  end
  report.program(
    "Math and diagrams",
    "gs",
    "ImageMagick cannot read LaTeX's PDF",
    "brew install ghostscript"
  )
  if shows and engine and env.executable("magick") and env.executable("gs") then
    report.add("Math and diagrams", "ok", "formulas and diagrams can be drawn as pictures")
  end
end

---@param report OrgPresentReport
local function optional(report)
  if report.env.module("orgmode") then
    report.add("Optional", "ok", "nvim-orgmode is installed: Org text is colored by its parser")
  else
    report.add(
      "Optional",
      "info",
      "nvim-orgmode is not installed: Org text on a slide is not colored"
    )
  end
  if report.env.module("sniprun") then
    report.add("Optional", "ok", "sniprun is installed: its output is drawn under a block")
  end
end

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
  local report = { env = env, add = add, program = program }
  neovim(report)
  local shows = pictures(report)
  titles(report)
  formulas(report, shows)
  optional(report)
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
