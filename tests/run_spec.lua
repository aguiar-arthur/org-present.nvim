local T = require("helpers")

T.case("present runners", function()
  local run = require("org-present.machine.run")
  local result
  run.exec(run.builtin.lua, "print('a', 1)", { dir = "/", lang = "lua" }, function(r)
    result = r
  end)
  T.eq(
    "Lua runs inside Neovim, print is its output",
    result,
    { code = 0, stdout = "a\t1", stderr = "" }
  )
  run.exec(run.builtin.lua, "error('boom')", { dir = "/", lang = "lua" }, function(r)
    result = r
  end)
  T.eq("a Lua error fails", { result.code, result.stderr:match("boom") }, { 1, "boom" })
  run.exec({ "no-such-program-here" }, "x", { dir = "/", lang = "x" }, function(r)
    result = r
  end)
  T.eq(
    "a missing program says so",
    result,
    { code = 127, stderr = "no-such-program-here is not installed" }
  )
  result = nil
  run.exec({ "sh", "-c" }, "echo out; echo err >&2; exit 3", { dir = "/", lang = "sh" }, function(r)
    result = r
  end)
  vim.wait(5000, function()
    return result ~= nil
  end)
  T.eq(
    "a command's output, errors and code",
    result,
    { code = 3, stdout = "out\n", stderr = "err\n" }
  )
  T.eq(
    "a runner set to false is gone, another added",
    { run.runners({ bash = false, go = { "go" } }).bash, run.runners({ go = { "go" } }).go },
    { nil, { "go" } }
  )
end)

T.case("Lua that does not end is stopped", function()
  local run = require("org-present.machine.run")
  local function lua(code)
    local result
    run.exec(run.builtin.lua, code, { dir = "/", lang = "lua", timeout = 100 }, function(r)
      result = r
    end)
    return result
  end
  T.eq(
    "an endless loop ends at the limit, and keeps what it printed",
    lua("print('before') while true do end"),
    { code = 124, stdout = "before", stderr = "timed out" }
  )
  T.eq(
    "so does one that catches its errors",
    lua("while true do pcall(function() while true do end end) end").code,
    124
  )
  T.eq("the limit does not outlive the run", debug.gethook(), nil)
  T.eq("Lua that ends in time is not touched", lua("print(1)").code, 0)
end)
