-- `#+INCLUDE:` lines of a deck replaced by the files they name. A file is read
-- through the function the caller gives, so nothing here touches the disk but
-- what the caller lets it.

local blocks = require("org-present.blocks")
local markup = require("org-present.markup")

local keyword = markup.keyword

local M = {}

local wrapped = { src = true, example = true, quote = true }

-- `"file" src lua :lines "5-10"` as a path, a block kind, its argument and a
-- range of lines.
local function include_args(value)
  local path, rest = value:match('^"([^"]+)"%s*(.*)$')
  if not path then
    path, rest = value:match("^(%S+)%s*(.*)$")
  end
  if not path then
    return nil
  end
  local from, to = rest:match(':lines%s+"(%d*)%-(%d*)"')
  local kind, arg = rest:match("^(%a+)%s*(%S*)")
  if arg and arg:sub(1, 1) == ":" then
    arg = ""
  end
  return path, kind and kind:lower(), arg, tonumber(from), tonumber(to)
end

-- The lines of a file, or nil when it cannot be read.
---@param path string
---@return string[]?
function M.readfile(path)
  local ok, lines = pcall(vim.fn.readfile, path)
  return ok and lines or nil
end

local max_depth = 5

-- A deck with each `#+INCLUDE: "file"` line replaced by the file's lines: as
-- Org text, or in a block with `src lang`, `example` or `quote`, and the lines
-- `:lines "5-10"` names (the last one left out, as Org does). A file that is
-- not there, includes itself or is nested too deep is a line saying so.
---@param lines string[]
---@param dir string the folder paths are relative to
---@param read? fun(path: string): string[]? how a file is read, `readfile` by default
---@param trail? string[] the files being included, outermost first
---@return string[] lines
---@return integer[] origin the row of `lines` each of them came from
function M.expand(lines, dir, read, trail)
  read = read or M.readfile
  trail = trail or {}
  local out, origin = {}, {}
  local inside = blocks.rows(blocks.regions(lines))
  local function put(text, row)
    out[#out + 1] = text
    origin[#out] = row
  end
  for i, line in ipairs(lines) do
    local key, value = keyword(line)
    if key ~= "include" or inside[i] then
      put(line, i)
    else
      local path, kind, arg, from, to = include_args(value)
      local full = path
        and vim.fs.normalize(path:match("^[/~]") and path or vim.fs.joinpath(dir, path))
      local content = { "[#+INCLUDE: nothing to include]" }
      if full and (vim.tbl_contains(trail, full) or #trail >= max_depth) then
        content = { ("[#+INCLUDE: %s includes itself, or is nested too deep]"):format(path) }
      elseif full then
        local got = read(full)
        if not got then
          content = { ("[#+INCLUDE: %s not found]"):format(path) }
        else
          if from or to then
            got = vim.list_slice(got, from or 1, (to or #got + 1) - 1)
          end
          if wrapped[kind] then
            content = { "#+begin_" .. kind .. (kind == "src" and arg ~= "" and " " .. arg or "") }
            vim.list_extend(content, got)
            content[#content + 1] = "#+end_" .. kind
          else
            content = M.expand(
              got,
              vim.fs.dirname(full),
              read,
              vim.list_extend(vim.deepcopy(trail), { full })
            )
          end
        end
      end
      for _, text in ipairs(content) do
        put(text, i)
      end
    end
  end
  return out, origin
end

return M
