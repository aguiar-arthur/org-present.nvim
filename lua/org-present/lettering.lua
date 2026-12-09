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

-- The font's size, as a share of the picture's height: room for capitals
-- and descenders, with a margin above and below.
M.size = 0.62

-- The width of a character, as a share of the font's size, for a monospace
-- font: where a title breaks into lines.
M.advance = 0.6

---@param font? string
---@return boolean
function M.ready(font)
  if type(font) ~= "string" or font == "" or vim.fn.executable("magick") ~= 1 then
    return false
  end
  local ok, snacks = pcall(require, "snacks")
  return ok
    and snacks.image ~= nil
    and snacks.image.supports_terminal()
    and vim.uv.fs_stat(vim.fs.normalize(font)) ~= nil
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
  return vim.fs.joinpath(vim.fn.stdpath("cache"), "org-present", key:sub(1, 32) .. ".png")
end

local queue, busy, waiting, failed = {}, false, {}, {}

local function next_job()
  local job = table.remove(queue, 1)
  if not job then
    busy = false
    return
  end
  busy = true
  local tmp = job.path .. ".tmp.png"
  vim.fn.mkdir(vim.fs.dirname(job.path), "p")
  vim.system(M.args(job.spec, tmp), { stdin = job.spec.text }, function(result)
    local ok = result.code == 0 and vim.uv.fs_rename(tmp, job.path)
    vim.schedule(function()
      failed[job.path] = not ok or nil
      local callbacks = waiting[job.path] or {}
      waiting[job.path] = nil
      for _, done in ipairs(callbacks) do
        done(ok and job.path or nil)
      end
      next_job()
    end)
  end)
end

---@param spec OrgPresentLettering
---@param done? fun(path?: string) called once the picture is made, or failed (nil)
---@return string? the picture, if it is made already
function M.get(spec, done)
  local path = M.path(spec)
  if vim.uv.fs_stat(path) then
    return path
  end
  if failed[path] then
    return nil
  end
  if waiting[path] then
    waiting[path][#waiting[path] + 1] = done
    return nil
  end
  waiting[path] = { done }
  queue[#queue + 1] = { spec = spec, path = path }
  if not busy then
    next_job()
  end
  return nil
end

return M
