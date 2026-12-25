-- Runs a slide's code: the program of each language, or Lua inside Neovim,
-- with a time limit.

local M = {}

M.timeout = 30000

-- Lua run inside Neovim holds the editor, so nothing outside it can end it:
-- a hook every so many instructions does. LuaJIT calls no hook from compiled
-- code, so the chunk is left to its interpreter. A call that blocks inside C
-- (`vim.fn.system`) is not ended before it returns.
---@param chunk function
---@param ms integer
---@return boolean ok
---@return any failure
---@return boolean timed_out
local function limited(chunk, ms)
  local deadline, timed_out = vim.uv.hrtime() + ms * 1e6, false
  if jit then
    jit.off(chunk, true)
  end
  local hook, mask, count = debug.gethook()
  local own = debug.getinfo(1, "S").source
  local function stop()
    if vim.uv.hrtime() > deadline and debug.getinfo(2, "S").source ~= own then
      timed_out = true
      -- The slide's own pcall may catch this error: from now on every
      -- instruction raises it, so the first one outside that pcall does.
      debug.sethook(stop, "", 1)
      error("timed out", 0)
    end
  end
  debug.sethook(stop, "", 10000)
  local ok, failure = pcall(chunk)
  debug.sethook(hook, mask, count)
  return ok, failure, timed_out
end

---@type table<string, OrgPresentRunner>
M.builtin = {
  bash = { "bash", "-c" },
  sh = { "sh", "-c" },
  zsh = { "zsh", "-c" },
  python = { "python3", "-c" },
  javascript = { "node", "-e" },
  js = { "node", "-e" },
  ruby = { "ruby", "-e" },
  clojure = { "bb", "-e" },
  lua = function(code, ctx)
    local out = {}
    local env = setmetatable({
      print = function(...)
        local parts = {}
        for i = 1, select("#", ...) do
          parts[#parts + 1] = tostring(select(i, ...))
        end
        out[#out + 1] = table.concat(parts, "\t")
      end,
    }, { __index = _G })
    local chunk, err = load(code, "=slide", "t", env)
    if not chunk then
      return { code = 1, stderr = err }
    end
    local ok, failure, timed_out = limited(chunk, ctx.timeout or M.timeout)
    return {
      code = ok and 0 or (timed_out and 124 or 1),
      stdout = table.concat(out, "\n"),
      stderr = ok and "" or tostring(failure),
    }
  end,
}

---@param overrides table<string, OrgPresentRunner|false>
---@return table<string, OrgPresentRunner>
function M.runners(overrides)
  local runners = vim.tbl_extend("force", M.builtin, overrides or {})
  for lang, runner in pairs(runners) do
    if runner == false then
      runners[lang] = nil
    end
  end
  return runners
end

---@param runner OrgPresentRunner
---@param code string
---@param ctx { dir: string, lang: string, timeout?: integer } timeout: milliseconds (default 30000)
---@param done fun(result: OrgPresentResult)
---@param heard? fun(data: string) what a program prints, as it does; called in a fast event
function M.exec(runner, code, ctx, done, heard)
  if type(runner) == "function" then
    local ok, result = pcall(runner, code, ctx)
    done(ok and (result or { code = 0 }) or { code = 1, stderr = tostring(result) })
    return
  end
  if vim.fn.executable(runner[1]) == 0 then
    done({ code = 127, stderr = runner[1] .. " is not installed" })
    return
  end
  local said = { stdout = {}, stderr = {} }
  local function listen(stream)
    return function(_, data)
      if data then
        table.insert(said[stream], data)
        if heard then
          heard(data)
        end
      end
    end
  end
  local function all(stream)
    return (table.concat(said[stream]):gsub("\r\n", "\n"))
  end
  local cmd = vim.list_extend(vim.deepcopy(runner), { code })
  -- What a program leaves in the background (`server &`) holds its output open
  -- after it ends, and `vim.system`'s own timeout stops only the program: run
  -- it in a process group, and stop the group.
  local grouped = vim.fn.has("win32") == 0
  local timer, late = assert(vim.uv.new_timer()), false
  local ok, process = pcall(vim.system, cmd, {
    cwd = ctx.dir,
    detach = grouped,
    -- Python holds back what it prints to a pipe until it ends.
    env = { PYTHONUNBUFFERED = "1" },
    stdout = listen("stdout"),
    stderr = listen("stderr"),
  }, function(out)
    timer:close()
    vim.schedule(function()
      local timed_out = late or out.signal == 15 or out.signal == 9
      done({
        code = out.code ~= 0 and out.code or (timed_out and 124 or 0),
        stdout = all("stdout"),
        stderr = timed_out and (all("stderr") .. "\ntimed out") or all("stderr"),
      })
    end)
  end)
  if not ok then
    timer:close()
    done({ code = 1, stderr = tostring(process) })
    return
  end
  timer:start(ctx.timeout or M.timeout, 0, function()
    late = true
    vim.uv.kill(grouped and -process.pid or process.pid, "sigterm")
  end)
end

return M
