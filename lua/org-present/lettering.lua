-- Large text for titles and headings, drawn by ImageMagick into a picture
-- that snacks.nvim shows like any other. Terminals draw every character at
-- one size; a picture is the only way to a bigger one.

local M = {}

---@class OrgPresentLettering
---@field text string
---@field font string path of a font file
---@field fg integer color of the text
---@field bg integer color behind it
---@field rows integer rows of the terminal the text is tall
---@field cell { width: integer, height: integer, scale: number } a terminal cell, in pixels
---@field background? boolean made ahead of time, after the pictures a slide waits for

-- The font's size, as a share of the picture's height: room for capitals
-- and descenders, with a margin above and below.
M.size = 0.62

-- The width of a character, as a share of the font's size, for a monospace
-- font: where a title breaks into lines.
M.advance = 0.6

-- The font asked of fontconfig when none is set.
M.default_font = "monospace:bold"

---@return boolean whether pictures of text can be made and shown here
function M.ready()
  if vim.fn.executable("magick") ~= 1 then
    return false
  end
  local ok, snacks = pcall(require, "snacks")
  return ok
    and type(snacks.image) == "table"
    and type(snacks.image.supports_terminal) == "function"
    and snacks.image.supports_terminal()
end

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
  local pattern = name ~= "" and name or M.default_font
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

---@return { width: integer, height: integer, scale: number }
function M.cell()
  local size = require("snacks").image.terminal.size()
  return { width = size.cell_width, height = size.cell_height, scale = size.scale or 1 }
end

---@param rows integer
---@param cell { width: integer, height: integer }
---@return number columns of the terminal one character takes
function M.columns(rows, cell)
  return math.floor(cell.height * rows * M.size) * M.advance / cell.width
end

-- The text goes to magick on its input, never in the command: there `%w`
-- would be a format escape and a leading `@` a file to read and draw.
---@param spec OrgPresentLettering
---@param out string
---@return string[] the magick command; spec.text is its input
function M.args(spec, out)
  local height = spec.cell.height * spec.rows
  return {
    "magick",
    "-background",
    ("#%06x"):format(spec.bg),
    "-fill",
    ("#%06x"):format(spec.fg),
    "-font",
    vim.fs.normalize(spec.font),
    "-pointsize",
    tostring(math.floor(height * M.size)),
    "label:@-",
    "-gravity",
    "center",
    "-extent",
    ("%%[fx:ceil(w/%d)*%d]x%d"):format(spec.cell.width, spec.cell.width, height),
    "-units",
    "PixelsPerInch",
    "-density",
    tostring(math.floor(96 * spec.cell.scale)),
    out,
  }
end

---@param spec OrgPresentLettering
---@return string where the picture is kept
function M.path(spec)
  local key = vim.fn.sha256(table.concat(M.args(spec, ""), "\n") .. "\n" .. spec.text)
  return vim.fs.joinpath(M.dir(), key:sub(1, 32) .. ".png")
end

---@return string the folder pictures are kept in
function M.dir()
  return vim.fs.joinpath(vim.fn.stdpath("cache"), "org-present")
end

-- What waits to be made: a picture a slide asks for now goes before the
-- ones made ahead of time, which wait their turn.
local urgent, ahead, running, waiting, failed = {}, {}, 0, {}, {}

-- How many pictures are made at once: LaTeX and ImageMagick each take a
-- core, so one is left to the editor.
M.limit = math.max(1, math.min(4, vim.uv.available_parallelism() - 1))

-- Forgets every picture, and what was learned about fonts and failures,
-- so that a new font or ImageMagick is tried again.
---@return integer pictures removed
function M.clear()
  local dir = M.dir()
  local count = #vim.fn.glob(vim.fs.joinpath(dir, "*.png"), false, true)
  vim.fn.delete(dir, "rf")
  fonts, failed = {}, {}
  return count
end

---@return integer pictures being made or waiting to be
function M.pending()
  return running + #urgent + #ahead
end

local pump

local function start(job)
  running = running + 1
  local tmp = job.path .. ".tmp.png"
  vim.fn.mkdir(vim.fs.dirname(job.path), "p")
  job.work(tmp, function(ok)
    ok = ok and vim.uv.fs_rename(tmp, job.path) or false
    vim.schedule(function()
      running = running - 1
      failed[job.path] = not ok or nil
      local callbacks = waiting[job.path] or {}
      waiting[job.path] = nil
      for _, done in ipairs(callbacks) do
        done(ok and job.path or nil)
      end
      pump()
    end)
  end)
end

function pump()
  while running < M.limit do
    local job = table.remove(urgent, 1) or table.remove(ahead, 1)
    if not job then
      return
    end
    start(job)
  end
end

-- Pictures are made a few at a time, each once: a slide asks again for one
-- on its way rather than starting it twice. One asked for now that is
-- waiting among those made ahead of time moves up to the front.
---@param path string where the picture is kept
---@param work fun(tmp: string, finish: fun(ok: boolean)) makes the picture at tmp
---@param done? fun(path?: string) called once the picture is made, or failed (nil)
---@param background? boolean made ahead of time, after the ones a slide is waiting for
---@return string? the picture, if it is made already
function M.make(path, work, done, background)
  if vim.uv.fs_stat(path) then
    return path
  end
  if failed[path] then
    return nil
  end
  if waiting[path] then
    waiting[path][#waiting[path] + 1] = done
    if not background then
      for i, job in ipairs(ahead) do
        if job.path == path then
          urgent[#urgent + 1] = table.remove(ahead, i)
          break
        end
      end
    end
    return nil
  end
  waiting[path] = { done }
  table.insert(background and ahead or urgent, { work = work, path = path })
  pump()
  return nil
end

---@param spec OrgPresentLettering
---@param done? fun(path?: string) called once the picture is made, or failed (nil)
---@return string? the picture, if it is made already
function M.get(spec, done)
  return M.make(M.path(spec), function(tmp, finish)
    vim.system(M.args(spec, tmp), { stdin = spec.text }, function(result)
      finish(result.code == 0)
    end)
  end, done, spec.background)
end

return M
