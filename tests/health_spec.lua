local T = require("helpers")
local health = require("org-present.presentation.health")

local function env(over)
  return vim.tbl_extend("force", {
    has = function()
      return true
    end,
    executable = function()
      return true
    end,
    snacks = function()
      return {
        image = {
          supports_terminal = function()
            return true
          end,
        },
      }
    end,
    module = function()
      return true
    end,
    font = function()
      return "/font.ttf"
    end,
  }, over or {})
end

local function levels(report)
  local out = {}
  for _, items in pairs(report) do
    for _, item in ipairs(items) do
      out[item.level] = (out[item.level] or 0) + 1
    end
  end
  return out
end

T.case("health with everything there", function()
  local report = health.report(env())
  T.eq("health: nothing to warn about", { levels(report).warn, levels(report).error }, {})
  T.eq(
    "health: it says formulas can be pictures",
    vim.iter(report["Math and diagrams"]):any(function(item)
      return item.text:find("drawn as pictures", 1, true) ~= nil
    end),
    true
  )
end)

T.case("health with nothing there", function()
  local report = health.report(env({
    executable = function()
      return false
    end,
    snacks = function()
      return nil
    end,
    module = function()
      return false
    end,
  }))
  T.eq("health: a missing program or plugin only warns, with what to do", {
    levels(report).error,
    levels(report).warn > 4,
    report["Large titles"][1].advice,
    report["Pictures"][1].advice[1]:find("snacks.nvim", 1, true) ~= nil,
  }, { nil, true, { "brew install imagemagick" }, true })
  T.eq("health: nvim-orgmode is only information", report["Optional"][1].level, "info")
end)

T.case("health with a terminal that shows no pictures", function()
  local report = health.report(env({
    snacks = function()
      return {
        image = {
          supports_terminal = function()
            return false
          end,
        },
      }
    end,
  }))
  T.eq("health: it says what a slide shows instead", {
    report["Pictures"][1].level,
    report["Pictures"][1].text:find("kitty graphics", 1, true) ~= nil,
    #(report["Math and diagrams"] or {}) > 0
      and vim.iter(report["Math and diagrams"]):any(function(item)
        return item.text:find("drawn as pictures", 1, true) ~= nil
      end),
  }, { "warn", true, false })
end)

T.case("health with an old Neovim", function()
  local report = health.report(env({
    has = function()
      return false
    end,
  }))
  T.eq("health: it is an error, the one thing that is required", report["Neovim"][1].level, "error")
end)

T.case("health with no font", function()
  local report = health.report(env({
    font = function()
      return nil
    end,
  }))
  T.eq("health: a font not found is a warning that names the option", {
    report["Large titles"][3].level,
    report["Large titles"][3].advice[1]:find("title_font", 1, true) ~= nil,
  }, { "warn", true })
end)

T.case("checkhealth output", function()
  local calls = {}
  for _, name in ipairs({ "start", "ok", "warn", "error", "info" }) do
    T.stub(vim.health, name, function(text, advice)
      calls[#calls + 1] = { name, text, advice }
    end)
  end
  health.check()
  T.eq("health: it starts one section, named for the plugin", calls[1], { "start", "org-present" })
  T.eq("health: every line says which part it is about", calls[2][2]:match("^%a+"), "Neovim")
  T.eq(
    "health: it runs here without error",
    pcall(function()
      return health.report()
    end),
    true
  )
end)
