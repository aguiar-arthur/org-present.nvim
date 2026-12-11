local T = require("helpers")

T.case("present runners", function()
  local run = require("org-present.run")
  local result
  run.exec(run.builtin.lua, "print('a', 1)", { dir = "/", lang = "lua" }, function(r)
    result = r
  end)
  T.eq(
    "present: Lua runs inside Neovim, print is its output",
    result,
    { code = 0, stdout = "a\t1", stderr = "" }
  )
  run.exec(run.builtin.lua, "error('boom')", { dir = "/", lang = "lua" }, function(r)
    result = r
  end)
  T.eq("present: a Lua error fails", { result.code, result.stderr:match("boom") }, { 1, "boom" })
  run.exec({ "no-such-program-here" }, "x", { dir = "/", lang = "x" }, function(r)
    result = r
  end)
  T.eq(
    "present: a missing program says so",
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
    "present: a command's output, errors and code",
    result,
    { code = 3, stdout = "out\n", stderr = "err\n" }
  )
  T.eq("present: output lines, errors in their color", run.lines(result), {
    { "out", "OrgPresentOutput" },
    { "err", "OrgPresentError" },
  })
  T.eq(
    "present: terminal colors are dropped",
    run.lines({ code = 0, stdout = "\27[31mred\27[0m" }),
    {
      { "red", "OrgPresentOutput" },
    }
  )
  T.eq(
    "present: success with nothing printed",
    run.lines({ code = 0 }),
    { { "✓", "OrgPresentOutput" } }
  )
  T.eq(
    "present: a runner set to false is gone, another added",
    { run.runners({ bash = false, go = { "go" } }).bash, run.runners({ go = { "go" } }).go },
    { nil, { "go" } }
  )
end)
