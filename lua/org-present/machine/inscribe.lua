-- Large text made into pictures: the font it is drawn in, where the picture
-- is kept and ImageMagick drawing it. lettering.lua says how it is drawn.

local cache = require("org-present.machine.cache")
local lettering = require("org-present.pure.lettering")

local M = {}

local function find(name)
  local file = vim.fs.normalize(name)
  if name ~= "" and vim.uv.fs_stat(file) then
    return file
  end
  -- A path that is not there is a mistake, not a name for fontconfig to
  -- replace with some other font.
  if name:find("/", 1, true) or vim.fn.executable("fc-match") ~= 1 then
    return nil
  end
  local pattern = name ~= "" and name or lettering.default_font
  local result = vim.system({ "fc-match", "-f", "%{family}\n%{file}", pattern }):wait()
  local families, found = (result.stdout or ""):match("^(.-)\n(.*)$")
  if result.code ~= 0 or not found or found == "" or not vim.uv.fs_stat(found) then
    return nil
  end
  -- fontconfig answers every name with some font; one of another family
  -- than the one asked for would draw the titles in the wrong font.
  local function bare(family)
    return family:lower():gsub("%s", "")
  end
  local wanted = bare(pattern:match("^[^:]*"))
  if name == "" or wanted == "" then
    return found
  end
  for family in vim.gsplit(families, ",", { plain = true }) do
    if bare(family) == wanted then
      return found
    end
  end
  return nil
end

local fonts = {}

---@param name string a font file, or a fontconfig name such as "JetBrains Mono:bold"; "" for monospace bold
---@return string? the font file, or nil when there is none
function M.font(name)
  if fonts[name] == nil then
    fonts[name] = find(name) or false
  end
  return fonts[name] or nil
end

---@param spec OrgPresentLettering
---@return string where the picture is kept
function M.path(spec)
  return vim.fs.joinpath(cache.dir(), lettering.key(spec) .. ".png")
end

-- Forgets every picture, and what was learned about fonts and failures,
-- so that a new font or ImageMagick is tried again.
---@return integer pictures removed
function M.clear()
  fonts = {}
  return cache.clear()
end

---@param spec OrgPresentLettering
---@param done? fun(path?: string) called once the picture is made, or failed (nil)
---@return string? the picture, if it is made already
function M.get(spec, done)
  return cache.request(M.path(spec), function(tmp, finish)
    vim.system(lettering.args(spec, tmp), { stdin = spec.text }, function(result)
      finish(result.code == 0)
    end)
  end, done, spec.priority)
end

return M
