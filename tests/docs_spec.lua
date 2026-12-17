local T = require("helpers")

-- The scripts under docs/ call the plugin's modules from a string, where no
-- test or linter sees a call to a function that has moved.
T.case("what the recording script asks of the plugin exists", function()
  local root = vim.fn.fnamemodify(debug.getinfo(1, "S").source:sub(2), ":p:h:h")
  local script = table.concat(vim.fn.readfile(root .. "/docs/record-ghostty.sh"), "\n")
  local seen = 0
  for module, name in script:gmatch('require%(\\"org%-present%.([%w_]+%.[%w_]+)\\"%)%.([%w_]+)') do
    seen = seen + 1
    local loaded = require("org-present." .. module)
    T.eq(("org-present.%s.%s is still there"):format(module, name), type(loaded[name]), "function")
  end
  T.eq("and the script does call some", seen > 0, true)
end)
