local M = {}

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
  lua = function(code)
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
    local ok, failure = pcall(chunk)
    return {
      code = ok and 0 or 1,
      stdout = table.concat(out, "\n"),
      stderr = ok and "" or tostring(failure),
    }
  end,
}

M.timeout = 30000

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

---@param result OrgPresentResult
---@return [string, string][]
function M.lines(result)
  local rows = {}
  local function add(text, hl)
    for _, line in ipairs(vim.split((text:gsub("\27%[[%d;]*m", "")), "\n", { trimempty = true })) do
      rows[#rows + 1] = { line, hl }
    end
  end
  add(result.stdout or "", "OrgPresentOutput")
  add(result.stderr or "", result.code == 0 and "OrgPresentOutput" or "OrgPresentError")
  if #rows == 0 then
    rows[1] = {
      result.code == 0 and "✓" or ("exit " .. result.code),
      result.code == 0 and "OrgPresentOutput" or "OrgPresentError",
    }
  end
  return rows
end

---@param runner OrgPresentRunner
---@param code string
---@param ctx { dir: string, lang: string }
---@param done fun(result: OrgPresentResult)
function M.exec(runner, code, ctx, done)
  if type(runner) == "function" then
    local ok, result = pcall(runner, code, ctx)
    done(ok and (result or { code = 0 }) or { code = 1, stderr = tostring(result) })
    return
  end
  if vim.fn.executable(runner[1]) == 0 then
    done({ code = 127, stderr = runner[1] .. " is not installed" })
    return
  end
  local cmd = vim.list_extend(vim.deepcopy(runner), { code })
  local ok, err = pcall(
    vim.system,
    cmd,
    { text = true, cwd = ctx.dir, timeout = M.timeout },
    function(out)
      vim.schedule(function()
        local timed_out = out.signal == 15 or out.signal == 9
        done({
          code = out.code ~= 0 and out.code or (timed_out and 124 or 0),
          stdout = out.stdout,
          stderr = timed_out and ((out.stderr or "") .. "\ntimed out") or out.stderr,
        })
      end)
    end
  )
  if not ok then
    done({ code = 1, stderr = tostring(err) })
  end
end

return M
