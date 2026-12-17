local T = require("helpers")

-- Every module is in one layer, and requires only modules of its own layer or
-- the ones below. CLAUDE.md says what each layer is for.
local layers = {
  {
    name = "pure",
    -- Values in, values out: no editor, no process, no disk, no timers.
    modules = {
      "blocks",
      "colors",
      "config",
      "decorate",
      "draw",
      "include",
      "latex",
      "lettering",
      "markup",
      "slides",
    },
    never = {
      "vim.api.nvim_buf",
      "vim.api.nvim_win",
      "vim.api.nvim_get_hl",
      "vim.api.nvim_set_hl",
      "vim.api.nvim_create",
      "vim.api.nvim_exec",
      "vim.api.nvim_del",
      "vim.api.nvim_list",
      "vim.api.nvim_call",
      "vim.api.nvim_command",
      "vim.api.nvim_feedkeys",
      "vim.api.nvim_open_win",
      "vim.api.nvim_set_current",
      "vim.api.nvim_get_current",
      "vim.api.nvim_set_decoration",
      "vim.bo",
      "vim.wo",
      "vim.o.",
      "vim.go",
      "vim.cmd",
      "vim.keymap",
      "vim.v.",
      "vim.uv",
      "vim.loop",
      "vim.system",
      "vim.fn.executable",
      "vim.fn.stdpath",
      "vim.fn.mkdir",
      "vim.fn.delete",
      "vim.fn.writefile",
      "vim.fn.readfile",
      "vim.fn.glob",
      "vim.fn.system",
      "vim.fn.tempname",
      "vim.fn.exists",
      "vim.fn.expand",
      "vim.fn.getcwd",
      "io.open",
      "vim.notify",
      "vim.defer_fn",
      "vim.schedule",
      "vim.health",
      "pcall(require",
    },
  },
  {
    name = "machine",
    -- What this computer does: files, programs, the terminal. No buffer, window or highlight.
    modules = { "cache", "files", "images", "inscribe", "run", "typeset" },
    never = {
      "vim.api.nvim_buf",
      "vim.api.nvim_win",
      "vim.api.nvim_get_hl",
      "vim.api.nvim_set_hl",
      "vim.api.nvim_create_buf",
      "vim.api.nvim_open_win",
      "vim.api.nvim_set_decoration",
      "vim.bo",
      "vim.wo",
      "vim.cmd",
      "vim.keymap",
    },
  },
  {
    name = "screen",
    -- What is on the screen: buffers, windows, highlights, pictures.
    modules = {
      "cursor",
      "extmarks",
      "formulas",
      "highlights",
      "outputs",
      "page",
      "pictures",
      "prefetch",
      "render",
      "titles",
      "ui",
      "window",
    },
  },
  {
    name = "presentation",
    -- A presentation from start to end, what its keys do, and what is told of it.
    modules = { "actions", "exec", "health", "init", "session" },
  },
}

local root = vim.fn.fnamemodify(debug.getinfo(1, "S").source:sub(2), ":p:h:h")
local dir = root .. "/lua/org-present/"

local function source(name)
  local lines = {}
  for _, line in ipairs(vim.fn.readfile(dir .. name .. ".lua")) do
    if not line:match("^%s*%-%-") then
      lines[#lines + 1] = (line:gsub("%s%-%-%s.*$", ""))
    end
  end
  return table.concat(lines, "\n")
end

local function requires(name)
  local found = {}
  for module in source(name):gmatch('require%("org%-present%.([%w_]+)"%)') do
    found[module] = true
  end
  return found
end

T.case("every module is in one layer", function()
  local rank, seen, repeated = {}, {}, {}
  for i, layer in ipairs(layers) do
    for _, name in ipairs(layer.modules) do
      repeated[#repeated + 1] = seen[name] and name or nil
      seen[name], rank[name] = true, i
    end
  end
  local files = vim.tbl_map(function(path)
    return vim.fn.fnamemodify(path, ":t:r")
  end, vim.fn.glob(dir .. "*.lua", false, true))
  table.sort(files)
  local listed = vim.tbl_keys(seen)
  table.sort(listed)
  T.eq("none is in two", repeated, {})
  T.eq("each file is in one, and each one named is a file", listed, files)
end)

T.case("a module requires its own layer or the ones below", function()
  local rank = {}
  for i, layer in ipairs(layers) do
    for _, name in ipairs(layer.modules) do
      rank[name] = i
    end
  end
  local up = {}
  for name, from in pairs(rank) do
    for module in pairs(requires(name)) do
      if (rank[module] or 0) > from then
        up[#up + 1] = ("%s (%s) requires %s (%s)"):format(
          name,
          layers[from].name,
          module,
          layers[rank[module]].name
        )
      end
    end
  end
  table.sort(up)
  T.eq("nothing requires upward", up, {})

  local state, cycle = {}, nil
  local function visit(name, path)
    if state[name] == "done" or cycle then
      return
    end
    if state[name] == "open" then
      cycle = table.concat(path, " > ") .. " > " .. name
      return
    end
    state[name] = "open"
    path[#path + 1] = name
    for module in pairs(requires(name)) do
      visit(module, path)
    end
    path[#path] = nil
    state[name] = "done"
  end
  for name in pairs(rank) do
    visit(name, {})
  end
  T.eq("and nothing requires itself round about", cycle, nil)
end)

T.case("a layer does not do what it is below", function()
  local found = {}
  for _, layer in ipairs(layers) do
    for _, name in ipairs(layer.modules) do
      local text = source(name)
      for _, call in ipairs(layer.never or {}) do
        if text:find(call, 1, true) then
          found[#found + 1] = ("%s (%s) uses %s"):format(name, layer.name, call)
        end
      end
    end
  end
  table.sort(found)
  T.eq("the pure layer is pure and the machine's has no screen", found, {})
end)

T.case("a pure module brings only pure modules along", function()
  local pure = layers[1].modules
  local script = vim.fn.tempname() .. ".lua"
  vim.fn.writefile({
    ("package.path = %q .. package.path"):format(root .. "/lua/?.lua;"),
    ("local pure = %s"):format(vim.inspect(pure)),
    "local brought = {}",
    "for _, name in ipairs(pure) do",
    "  for loaded in pairs(package.loaded) do",
    '    if loaded:find("^org%-present") then package.loaded[loaded] = nil end',
    "  end",
    '  require("org-present." .. name)',
    "  local all = {}",
    "  for loaded in pairs(package.loaded) do",
    '    if loaded:find("^org%-present") then all[#all + 1] = loaded:sub(13) end',
    "  end",
    "  table.sort(all)",
    "  brought[name] = all",
    "end",
    "io.stdout:write(vim.json.encode(brought))",
  }, script)
  local out = vim.system({ vim.v.progpath, "--headless", "--clean", "-l", script }):wait()
  vim.fn.delete(script)
  local brought = vim.json.decode(out.stdout)
  local allowed = {}
  for _, name in ipairs(pure) do
    allowed[name] = true
  end
  local outside = {}
  for name, modules in pairs(brought) do
    for _, module in ipairs(modules) do
      if not allowed[module] then
        outside[#outside + 1] = name .. " brings " .. module
      end
    end
  end
  table.sort(outside)
  T.eq("loaded alone, none brings a module that is not pure", outside, {})
  T.eq("and every one was loaded", #vim.tbl_keys(brought), #pure)
end)
