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
end)
