-- LaTeX math in the text of a slide: where a formula or a diagram is, and, for
-- where it cannot be a picture, the formula as text, with the commands that
-- have a Unicode character written with it. Pure: it draws nothing; typeset.lua
-- makes the pictures.

local markup = require("org-present.pure.markup")

local M = {}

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

return M
