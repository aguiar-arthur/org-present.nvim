local T = require("helpers")

T.case("present options", function()
  local configure = require("org-present.config")
  local config = configure.merge({ width = 80, keys = { next = { "j" } } })
  T.eq("present: an option replaces its default", config.width, 80)
  T.eq("present: a key list replaces only its action's", { config.keys.next, config.keys.prev }, {
    { "j" },
    configure.defaults.keys.prev,
  })
  local function failure(opts)
    local ok, err = pcall(configure.merge, opts)
    return not ok and tostring(err) or nil
  end
  T.eq(
    "present: a misspelled option is named",
    failure({ widht = 80 }),
    'org-present: unknown option "widht"'
  )
  T.eq(
    "present: an unknown action is named",
    failure({ keys = { jump = { "j" } } }),
    'org-present: unknown action "jump" in keys'
  )
  T.eq(
    "present: keys must be a list",
    failure({ keys = { next = "j" } }),
    "org-present: keys.next must be a list of keys"
  )
  T.eq("present: a wrong type is refused", failure({ width = "wide" }) ~= nil, true)
  T.eq("present: formulas are drawn at the text's size by default", configure.merge().math_scale, 1)
  T.eq(
    "present: formulas can be drawn larger",
    configure.merge({ math_scale = 1.5 }).math_scale,
    1.5
  )
  T.eq(
    "present: a formula size of zero is refused",
    failure({ math_scale = 0 }),
    "org-present: math_scale must be a number above 0, not 0"
  )
  T.eq(
    "present: and so is a slide width of zero or less",
    { failure({ width = 0 }), failure({ width = -4 }) },
    {
      "org-present: width must be a number above 0, not 0",
      "org-present: width must be a number above 0, not -4",
    }
  )
end)

T.case("step_lists option", function()
  local config = require("org-present.config")
  T.eq("present: step_lists is off by default", config.merge().step_lists, false)
  T.eq("present: it can be turned on", config.merge({ step_lists = true }).step_lists, true)
  T.eq(
    "present: a value that is not a boolean is refused",
    (pcall(config.merge, { step_lists = 1 })),
    false
  )
end)
