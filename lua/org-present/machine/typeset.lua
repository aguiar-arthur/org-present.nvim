-- LaTeX math, drawn by LaTeX and ImageMagick into pictures that snacks.nvim
-- shows: a formula in a line of text one row tall, a display formula as many
-- rows as it needs. Where a picture cannot be made, latex.lua writes it as text.

local cache = require("org-present.machine.cache")
local images = require("org-present.machine.images")
local latex = require("org-present.pure.latex")

local M = {}

---@class OrgPresentMath
---@field tex string the formula without its delimiters, or a whole environment
---@field display boolean a formula on its own lines, or one in a line of text
---@field env? string the environment a display formula is written in, such as `align`
---@field header? string the file's #+LATEX_HEADER lines
---@field fg integer color of the formula
---@field scale? number how much larger than the text it is drawn (default 1)
---@field priority? OrgPresentPriority
---@field cell { width: integer, height: integer, scale: number } a terminal cell, in pixels

-- The formula's font size, as a share of a row's height.
M.inline_size = 0.8
M.display_size = 1.0

---@return string[]? the command that turns formula.tex into formula.pdf, nil without LaTeX
function M.engine()
  if vim.fn.executable("pdflatex") == 1 then
    return {
      "pdflatex",
      "-no-shell-escape",
      "-interaction=nonstopmode",
      "-halt-on-error",
      "formula.tex",
    }
  end
  if vim.fn.executable("tectonic") == 1 then
    return { "tectonic", "--chatter", "minimal", "formula.tex" }
  end
  return nil
end

---@return boolean whether formulas can be made into pictures and shown here
function M.ready()
  return M.engine() ~= nil and images.ready()
end

-- Packages that paint white under their drawings, which hides text in a dark
-- theme's color: they are told to paint with the text's own color, thinly.
local repaint = {
  pgfgantt = "\\ganttset{canvas/.append style={fill=none},title/.append style={fill=none},"
    .. "bar/.append style={fill=.,fill opacity=0.4},group/.append style={fill=.},"
    .. "milestone/.append style={fill=.}}",
  ["pgf-umlsd"] = "\\usepackage{etoolbox}\\apptocmd{\\sequencediagram}{"
    .. "\\tikzstyle{inststyle}=[rectangle,draw,anchor=west,minimum height=0.8cm,minimum width=1.6cm]"
    .. "\\tikzstyle{threadstyle}=[draw,fill=.,fill opacity=0.3]}{}{}",
}

-- Header commands that need a package. The header is added to formulas too,
-- which load none of them, and one unknown command there fails every one.
local wanted = {
  usetikzlibrary = "tikz",
  tikzset = "tikz",
  tikzstyle = "tikz",
  usepgfplotslibrary = "pgfplots",
  pgfplotsset = "pgfplots",
}

---@param spec OrgPresentMath
---@return string the LaTeX document of one formula
function M.source(spec)
  local body = spec.env and spec.tex
    or spec.display and ("$\\displaystyle " .. spec.tex .. "$")
    or ("$" .. spec.tex .. "$")
  local package = latex.diagrams[spec.env or ""]
  -- varwidth keeps a page as narrow as a line of text, which cuts a wide
  -- diagram off; a formula needs it for its display environments.
  local options = package and "preview,border=2pt,12pt" or "preview,varwidth,border=2pt,12pt"
  local source = {
    "\\documentclass[" .. options .. "]{standalone}",
    "\\usepackage{amsmath,amssymb}",
    "\\usepackage{xcolor}",
  }
  if package then
    source[#source + 1] = "\\usepackage{" .. package .. "}"
    source[#source + 1] = repaint[package]
    if spec.tex:find("axis}", 1, true) then
      source[#source + 1] = "\\usepackage{pgfplots}\\pgfplotsset{compat=newest}"
    end
    if spec.tex:find("\\pie[%[{%s]") then
      source[#source + 1] = "\\usepackage{pgf-pie}"
    end
  end
  if spec.header and spec.header ~= "" then
    for command in spec.header:gmatch("\\(%a+)") do
      if wanted[command] then
        source[#source + 1] = "\\usepackage{" .. wanted[command] .. "}"
      end
    end
    source[#source + 1] = spec.header
  end
  vim.list_extend(source, {
    "\\begin{document}",
    ("\\color[HTML]{%06X}"):format(spec.fg),
    body,
    "\\end{document}",
    "",
  })
  return table.concat(source, "\n")
end

-- The PDF is drawn at the density that makes LaTeX's 12pt the font size
-- asked for (12pt is a sixth of an inch), trimmed, and set on a canvas of
-- whole cells: one row for a formula in a line, the rows it needs for a
-- display one. The picture's density tells snacks.nvim one pixel is one.
---@param spec OrgPresentMath
---@param pdf string
---@param out string
---@return string[] the magick command
function M.args(spec, pdf, out)
  local cw, ch = spec.cell.width, spec.cell.height
  local size = (spec.display and M.display_size or M.inline_size) * (spec.scale or 1)
  local args = { "magick", "-density", tostring(math.floor(6 * ch * size)), pdf .. "[0]" }
  vim.list_extend(args, { "-trim", "+repage" })
  local extent
  if spec.display then
    extent = ("%%[fx:ceil((w+%d)/%d)*%d]x%%[fx:ceil(h/%d)*%d]"):format(cw * 2, cw, cw, ch, ch)
  else
    vim.list_extend(args, { "-resize", ("x%d>"):format(ch) })
    extent = ("%%[fx:ceil(w/%d)*%d]x%d"):format(cw, cw, ch)
  end
  vim.list_extend(args, {
    "-background",
    "none",
    "-gravity",
    "center",
    "-extent",
    extent,
    "-units",
    "PixelsPerInch",
    "-density",
    tostring(math.floor(96 * spec.cell.scale)),
    out,
  })
  return args
end

---@param spec OrgPresentMath
---@return string where the picture is kept
function M.path(spec)
  local engine = M.engine() or {}
  local key = table.concat(M.args(spec, "", ""), "\n") .. "\n" .. (engine[1] or "") .. "\n"
  return vim.fs.joinpath(cache.dir(), vim.fn.sha256(key .. M.source(spec)):sub(1, 32) .. ".png")
end

local failures = {}

---@param spec OrgPresentMath
---@return string? what LaTeX said of a formula or diagram it could not typeset
function M.failure(spec)
  return failures[M.path(spec)]
end

---@param spec OrgPresentMath
---@param done? fun(path?: string) called once the picture is made, or failed (nil)
---@return string? the picture, if it is made already
function M.get(spec, done)
  local engine = M.engine()
  if not engine then
    return nil
  end
  return cache.request(M.path(spec), function(tmp, finish)
    local dir = vim.fn.tempname()
    vim.fn.mkdir(dir, "p")
    vim.fn.writefile(
      vim.split(M.source(spec), "\n", { trimempty = true }),
      vim.fs.joinpath(dir, "formula.tex")
    )
    local function over(ok)
      vim.schedule(function()
        vim.fn.delete(dir, "rf")
      end)
      finish(ok)
    end
    vim.system(engine, { cwd = dir, timeout = 30000 }, function(ran)
      if ran.code ~= 0 then
        local said = (ran.stdout or "") .. "\n" .. (ran.stderr or "")
        return vim.schedule(function()
          failures[M.path(spec)] = said:match("\n(! [^\n]*)") or said:match("(error: [^\n]*)")
          over(false)
        end)
      end
      vim.schedule(function()
        local pdf = vim.fs.joinpath(dir, "formula.pdf")
        vim.system(M.args(spec, pdf, tmp), {}, function(result)
          over(result.code == 0)
        end)
      end)
    end)
  end, done, spec.priority)
end

---@param path string a PNG file
---@return { width: integer, height: integer }? its size in pixels
function M.size(path)
  local file = io.open(path, "rb")
  if not file then
    return nil
  end
  local head = file:read(24)
  file:close()
  if not head or #head < 24 or head:sub(2, 4) ~= "PNG" then
    return nil
  end
  local function number(at)
    local a, b, c, d = head:byte(at, at + 3)
    return ((a * 256 + b) * 256 + c) * 256 + d
  end
  return { width = number(17), height = number(21) }
end

return M
