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

T.case("a program is heard while it runs", function()
  local run = require("org-present.machine.run")
  local heard, result, early = {}, nil, nil
  run.exec(
    { "sh", "-c" },
    "echo one; sleep 0.3; printf 'two\\r\\n'",
    { dir = "/", lang = "sh" },
    function(r)
      result = r
    end,
    function(data)
      heard[#heard + 1] = data
      early = early or result == nil
    end
  )
  vim.wait(5000, function()
    return result ~= nil
  end)
  T.eq("each part as it comes, before the end", { heard, early }, { { "one\n", "two\r\n" }, true })
  T.eq("and all of it at the end", result, { code = 0, stdout = "one\ntwo\n", stderr = "" })
end)

T.case("the limit covers what a program leaves in the background", function()
  local run = require("org-present.machine.run")
  local function sh(code)
    local result
    local started = vim.uv.hrtime()
    run.exec({ "sh", "-c" }, code, { dir = "/", lang = "sh", timeout = 500 }, function(r)
      result = r
    end)
    vim.wait(5000, function()
      return result ~= nil
    end)
    return result, (vim.uv.hrtime() - started) / 1e9 < 3
  end
  local result, soon = sh("sleep 4 & echo $!")
  T.eq(
    "it ends at the limit, and keeps what it printed",
    { soon, result.code, result.stderr },
    { true, 124, "\ntimed out" }
  )
  local pid = tonumber(result.stdout)
  T.eq(
    "and is not left running",
    vim.wait(2000, function()
      return vim.uv.kill(pid, 0) ~= 0
    end),
    true
  )
  local apart
  result, apart = sh("sleep 1 >/dev/null 2>&1 & echo started")
  T.eq(
    "one that does not hold the output is not waited for",
    { apart, result },
    { true, { code = 0, stdout = "started\n", stderr = "" } }
  )
end)

T.case("the latest lines of a running program", function()
  local draw = require("org-present.pure.draw")
  T.eq("nothing printed is no row", draw.latest("", 2), {})
  T.eq(
    "only the last ones, without colors",
    draw.latest("a\nb\r\n\27[31mc\27[0m\n", 2),
    { { "b", "OrgPresentOutput" }, { "c", "OrgPresentOutput" } }
  )
end)
