local T = require("helpers")

T.case("present options", function()
  local configure = require("org-present.pure.config")
  local config = configure.merge({ width = 80, keys = { next = { "j" } } })
  T.eq("an option replaces its default", config.width, 80)
  T.eq("a key list replaces only its action's", { config.keys.next, config.keys.prev }, {
    { "j" },
    configure.defaults.keys.prev,
  })
  local function failure(opts)
    local ok, err = pcall(configure.merge, opts)
    return not ok and tostring(err) or nil
  end
  T.eq(
    "a misspelled option is named",
    failure({ widht = 80 }),
    'org-present: unknown option "widht"'
  )
  T.eq(
    "an unknown action is named",
    failure({ keys = { jump = { "j" } } }),
    'org-present: unknown action "jump" in keys'
  )
  T.eq(
    "keys must be a list",
    failure({ keys = { next = "j" } }),
    "org-present: keys.next must be a list of keys"
  )
  T.eq("a wrong type is refused", failure({ width = "wide" }) ~= nil, true)
  T.eq("formulas are drawn at the text's size by default", configure.merge().math_scale, 1)
  T.eq("formulas can be drawn larger", configure.merge({ math_scale = 1.5 }).math_scale, 1.5)
  T.eq(
    "a formula size of zero is refused",
    failure({ math_scale = 0 }),
    "org-present: math_scale must be a number above 0, not 0"
  )
  T.eq(
    "and a time limit of zero",
    failure({ timeout = 0 }),
    "org-present: timeout must be a number above 0, not 0"
  )
  T.eq(
    "and so is a slide width of zero or less",
    { failure({ width = 0 }), failure({ width = -4 }) },
    {
      "org-present: width must be a number above 0, not 0",
      "org-present: width must be a number above 0, not -4",
    }
  )
end)

T.case("step_lists option", function()
  local config = require("org-present.pure.config")
  T.eq("step_lists is off by default", config.merge().step_lists, false)
  T.eq("it can be turned on", config.merge({ step_lists = true }).step_lists, true)
  T.eq("a value that is not a boolean is refused", (pcall(config.merge, { step_lists = 1 })), false)
end)
