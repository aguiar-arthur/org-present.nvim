-- LaTeX math, drawn by LaTeX and ImageMagick into pictures that snacks.nvim
-- shows: a formula in a line of text one row tall, a display formula as many
-- rows as it needs. Where pictures do not show, a formula is text, with the
-- commands that have a Unicode character written with it.

local lettering = require("org-present.lettering")
local markup = require("org-present.markup")

local M = {}

---@class OrgPresentMath
---@field tex string the formula without its delimiters, or a whole environment
---@field display boolean a formula on its own lines, or one in a line of text
---@field env? string the environment a display formula is written in, such as `align`
---@field header? string the file's #+LATEX_HEADER lines
---@field fg integer color of the formula
---@field scale? number how much larger than the text it is drawn (default 1)
---@field background? boolean made ahead of time, after the pictures a slide waits for
---@field cell { width: integer, height: integer, scale: number } a terminal cell, in pixels

-- The formula's font size, as a share of a row's height.
M.inline_size = 0.8
M.display_size = 1.0

-- Environments drawn as display math; any other \begin is text.
M.environments = {}
for _, name in ipairs({ "equation", "align", "gather", "multline", "eqnarray", "flalign" }) do
  M.environments[name] = true
  M.environments[name .. "*"] = true
end
M.environments.displaymath = true

-- Environments that draw a diagram, and the package each one is in.
M.diagrams = {
  tikzpicture = "tikz",
  tikzcd = "tikz-cd",
  forest = "forest",
  ganttchart = "pgfgantt",
  sequencediagram = "pgf-umlsd",
  circuitikz = "circuitikz",
}

---@param line string
---@return { first: integer, last: integer, tex: string }[] formulas in a line of text, by byte
function M.inline(line)
  local code = vim.tbl_filter(function(span)
    return span.kind == "verbatim" or span.kind == "code"
  end, markup.spans(line))
  local function in_code(at)
    for _, span in ipairs(code) do
      if span.first <= at and at <= span.last then
        return true
      end
    end
    return false
  end
  local spans, i = {}, 1
  while i <= #line do
    local c, after = line:sub(i, i), line:sub(i + 1, i + 1)
    local found
    if line:sub(i - 1, i - 1) == "\\" or in_code(i) then
      found = nil
    elseif c == "\\" and after == "(" then
      local e = line:find("\\)", i + 2, true)
      found = e and { first = i, last = e + 1, tex = line:sub(i + 2, e - 1) }
    elseif c == "$" and after ~= "$" and line:sub(i - 1, i - 1) ~= "$" then
      -- Org's rule: no blank or `.,;$` just inside the opening `$`, no blank
      -- or `.,$` just inside the closing one, and after it a blank, a
      -- punctuation mark or the end of the line.
      if after ~= "" and not after:match("[%s%.,;]") then
        local e = line:find("$", i + 1, true)
        while e do
          local inside, next_char = line:sub(e - 1, e - 1), line:sub(e + 1, e + 1)
          if
            not inside:match("[%s%.,]")
            and line:sub(e - 1, e - 1) ~= "\\"
            and (next_char == "" or next_char:match("[%s%p]"))
            and next_char ~= "$"
          then
            break
          end
          e = line:find("$", e + 1, true)
        end
        found = e and { first = i, last = e, tex = line:sub(i + 1, e - 1) }
      end
    end
    if found and not in_code(found.last) then
      spans[#spans + 1] = found
      i = found.last + 1
    else
      i = i + 1
    end
  end
  return spans
end

---@param rows string[]
---@param i integer
---@return integer? last row of a display formula that starts at row i, string? tex, string? env
function M.block(rows, i)
  local row = rows[i]
  local function upto(close, first)
    local parts = { first }
    for j = i + 1, #rows do
      local before = rows[j]:match("^(.-)" .. close .. "%s*$")
      if before then
        parts[#parts + 1] = before
        return j, vim.trim(table.concat(parts, "\n"))
      end
      parts[#parts + 1] = rows[j]
    end
  end
  local tex = row:match("^%s*\\%[(.-)\\%]%s*$") or row:match("^%s*%$%$(.-)%$%$%s*$")
  if tex and vim.trim(tex) ~= "" then
    return i, vim.trim(tex)
  end
  local rest = row:match("^%s*\\%[(.*)$")
  if rest then
    return upto("\\%]", rest)
  end
  rest = row:match("^%s*%$%$(.*)$")
  if rest then
    return upto("%$%$", rest)
  end
  local env = row:match("^%s*\\begin{([%a*]+)}")
  if env and (M.environments[env] or M.diagrams[env]) then
    local close = "\\end{" .. env .. "}"
    for j = i, #rows do
      if rows[j]:find(close, 1, true) then
        return j, vim.trim(table.concat(vim.list_slice(rows, i, j), "\n")), env
      end
    end
  end
  return nil
end

-- stylua: ignore
local symbols = {
  alpha = "α", beta = "β", gamma = "γ", delta = "δ", epsilon = "ε", varepsilon = "ε",
  zeta = "ζ", eta = "η", theta = "θ", vartheta = "ϑ", iota = "ι", kappa = "κ",
  lambda = "λ", mu = "μ", nu = "ν", xi = "ξ", pi = "π", rho = "ρ", sigma = "σ",
  tau = "τ", upsilon = "υ", phi = "φ", varphi = "φ", chi = "χ", psi = "ψ", omega = "ω",
  Gamma = "Γ", Delta = "Δ", Theta = "Θ", Lambda = "Λ", Xi = "Ξ", Pi = "Π", Sigma = "Σ",
  Upsilon = "Υ", Phi = "Φ", Psi = "Ψ", Omega = "Ω",
  cdot = "·", times = "×", div = "÷", pm = "±", mp = "∓", ast = "∗", star = "⋆",
  le = "≤", leq = "≤", ge = "≥", geq = "≥", ne = "≠", neq = "≠", approx = "≈",
  equiv = "≡", sim = "∼", simeq = "≃", cong = "≅", propto = "∝", ll = "≪", gg = "≫",
  infty = "∞", partial = "∂", nabla = "∇", forall = "∀", exists = "∃", neg = "¬",
  to = "→", rightarrow = "→", leftarrow = "←", leftrightarrow = "↔", Rightarrow = "⇒",
  Leftarrow = "⇐", Leftrightarrow = "⇔", iff = "⇔", implies = "⇒", mapsto = "↦",
  sum = "∑", prod = "∏", int = "∫", iint = "∬", oint = "∮", sqrt = "√",
  ["in"] = "∈", notin = "∉", ni = "∋", subset = "⊂", subseteq = "⊆", supset = "⊃",
  supseteq = "⊇", cup = "∪", cap = "∩", setminus = "∖", emptyset = "∅", varnothing = "∅",
  land = "∧", wedge = "∧", lor = "∨", vee = "∨", oplus = "⊕", otimes = "⊗", circ = "∘",
  ldots = "…", cdots = "⋯", dots = "…", vdots = "⋮", ddots = "⋱",
  ell = "ℓ", hbar = "ℏ", Re = "ℜ", Im = "ℑ", aleph = "ℵ", angle = "∠", perp = "⊥",
  parallel = "∥", langle = "⟨", rangle = "⟩", lfloor = "⌊", rfloor = "⌋",
  lceil = "⌈", rceil = "⌉", quad = "  ", qquad = "    ",
}
-- stylua: ignore
local raised = {
  ["0"] = "⁰", ["1"] = "¹", ["2"] = "²", ["3"] = "³", ["4"] = "⁴", ["5"] = "⁵",
  ["6"] = "⁶", ["7"] = "⁷", ["8"] = "⁸", ["9"] = "⁹", ["+"] = "⁺", ["-"] = "⁻",
  ["="] = "⁼", ["("] = "⁽", [")"] = "⁾", n = "ⁿ", i = "ⁱ", T = "ᵀ",
}
-- stylua: ignore
local lowered = {
  ["0"] = "₀", ["1"] = "₁", ["2"] = "₂", ["3"] = "₃", ["4"] = "₄", ["5"] = "₅",
  ["6"] = "₆", ["7"] = "₇", ["8"] = "₈", ["9"] = "₉", ["+"] = "₊", ["-"] = "₋",
  ["="] = "₌", ["("] = "₍", [")"] = "₎", a = "ₐ", e = "ₑ", h = "ₕ", i = "ᵢ", j = "ⱼ",
  k = "ₖ", l = "ₗ", m = "ₘ", n = "ₙ", o = "ₒ", p = "ₚ", r = "ᵣ", s = "ₛ", t = "ₜ",
  u = "ᵤ", v = "ᵥ", x = "ₓ",
}

local function shift(text, chars, mark)
  local out = {}
  for c in text:gmatch(".") do
    if not chars[c] then
      return mark .. "(" .. text .. ")"
    end
    out[#out + 1] = chars[c]
  end
  return table.concat(out)
end

local function script(tex, mark, chars)
  local escaped = "%" .. mark
  tex = tex:gsub(escaped .. "(%w)", function(c)
    return chars[c] or (mark .. c)
  end)
  return (
    tex:gsub(escaped .. "(%b{})", function(group)
      return shift(group:sub(2, -2):gsub("%s", ""), chars, mark)
    end)
  )
end

---@param tex string a formula without its delimiters
---@return string the formula as text, for where it cannot be a picture
function M.text(tex)
  tex = tex:gsub("\\\\", " "):gsub("\\left", ""):gsub("\\right", "")
  tex = tex:gsub("\\[,;:]", " "):gsub("\\!", "")
  for _, name in ipairs({ "text", "mathrm", "mathbf", "mathit", "mathsf", "mathcal", "mathbb" }) do
    tex = tex:gsub("\\" .. name .. "%s*(%b{})", function(group)
      return group:sub(2, -2)
    end)
  end
  tex = tex:gsub("\\operatorname%s*(%b{})", function(group)
    return group:sub(2, -2)
  end)
  local function bare(group)
    local inner = group:sub(2, -2)
    return inner:match("^[%w\128-\255\\]+$") and inner or "(" .. inner .. ")"
  end
  tex = tex:gsub("\\sqrt%s*(%b{})", function(group)
    return "√" .. bare(group)
  end)
  local before
  repeat
    before = tex
    tex = tex:gsub("\\[dt]?frac%s*(%b{})%s*(%b{})", function(a, b)
      return bare(a) .. "/" .. bare(b)
    end)
  until tex == before
  tex = script(tex, "^", raised)
  tex = script(tex, "_", lowered)
  tex = tex:gsub("\\(%a+)", function(name)
    return symbols[name] or name
  end)
  tex = tex:gsub("[{}]", ""):gsub("&", ""):gsub("%s+", " ")
  return vim.trim(tex)
end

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
  return M.engine() ~= nil and lettering.ready()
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
  local package = M.diagrams[spec.env or ""]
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
  return vim.fs.joinpath(lettering.dir(), vim.fn.sha256(key .. M.source(spec)):sub(1, 32) .. ".png")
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
  return lettering.make(M.path(spec), function(tmp, finish)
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
    vim.system(engine, { cwd = dir, timeout = 30000 }, function(latex)
      if latex.code ~= 0 then
        local said = (latex.stdout or "") .. "\n" .. (latex.stderr or "")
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
  end, done, spec.background)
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
