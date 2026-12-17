local M = {}

local kinds = {
  ["*"] = "bold",
  ["/"] = "italic",
  ["_"] = "underline",
  ["="] = "verbatim",
  ["~"] = "code",
  ["+"] = "strikethrough",
}
local opens_after = "[%s%-%({'\"]"
local closes_before = "[%s%-%.,:;!%?'\"%)}%[]"

local function closing(line, mark, from)
  local e = line:find(mark, from, true)
  while e do
    local after = line:sub(e + 1, e + 1)
    if line:sub(e - 1, e - 1):match("%S") and (after == "" or after:match(closes_before)) then
      return e
    end
    e = line:find(mark, e + 1, true)
  end
end

function M.spans(line)
  local spans, s = {}, 1
  while s <= #line do
    local mark = line:sub(s, s)
    local next_char = line:sub(s + 1, s + 1)
    local e = kinds[mark]
      and (s == 1 or line:sub(s - 1, s - 1):match(opens_after))
      and next_char:match("%S")
      and next_char ~= mark
      and closing(line, mark, s + 2)
    if e then
      spans[#spans + 1] = { first = s, last = e, kind = kinds[mark] }
      s = e + 1
    else
      s = s + 1
    end
  end
  return spans
end

---@class OrgPresentLink
---@field first integer byte of the first `[`
---@field last integer byte of the last `]`
---@field shown integer byte where the text that shows begins
---@field shown_last integer byte where it ends

-- The links of a line, `[[target][description]]` and `[[target]]`: what shows
-- is the description, or the target when there is none.
---@param line string
---@return OrgPresentLink[]
function M.links(line)
  local out, init = {}, 1
  while true do
    local s = line:find("[[", init, true)
    if not s then
      return out
    end
    local target, desc, after = line:match("^%[%[([^%]]+)%]%[([^%]]+)%]%]()", s)
    if target then
      out[#out + 1] = {
        first = s,
        last = after - 1,
        shown = s + 2 + #target + 2,
        shown_last = after - 3,
      }
      init = after
    else
      target, after = line:match("^%[%[([^%]]+)%]%]()", s)
      if target then
        out[#out + 1] = { first = s, last = after - 1, shown = s + 2, shown_last = after - 3 }
        init = after
      else
        init = s + 2
      end
    end
  end
end

-- The line as it reads once links show only their text.
---@param line string
---@return string
function M.unlink(line)
  local out, from = {}, 1
  for _, link in ipairs(M.links(line)) do
    out[#out + 1] = line:sub(from, link.first - 1)
    out[#out + 1] = line:sub(link.shown, link.shown_last)
    from = link.last + 1
  end
  out[#out + 1] = line:sub(from)
  return table.concat(out)
end

-- What Org calls entities: `\name`, written as the symbol it stands for.
local entities = {
  alpha = "α",
  beta = "β",
  gamma = "γ",
  delta = "δ",
  epsilon = "ε",
  zeta = "ζ",
  eta = "η",
  theta = "θ",
  iota = "ι",
  kappa = "κ",
  lambda = "λ",
  mu = "μ",
  nu = "ν",
  xi = "ξ",
  pi = "π",
  rho = "ρ",
  sigma = "σ",
  tau = "τ",
  upsilon = "υ",
  phi = "φ",
  chi = "χ",
  psi = "ψ",
  omega = "ω",
  Gamma = "Γ",
  Delta = "Δ",
  Theta = "Θ",
  Lambda = "Λ",
  Xi = "Ξ",
  Pi = "Π",
  Sigma = "Σ",
  Upsilon = "Υ",
  Phi = "Φ",
  Psi = "Ψ",
  Omega = "Ω",
  to = "→",
  rightarrow = "→",
  leftarrow = "←",
  leftrightarrow = "↔",
  uparrow = "↑",
  downarrow = "↓",
  Rightarrow = "⇒",
  Leftarrow = "⇐",
  Leftrightarrow = "⇔",
  mapsto = "↦",
  times = "×",
  div = "÷",
  pm = "±",
  mp = "∓",
  cdot = "·",
  bullet = "•",
  star = "⋆",
  leq = "≤",
  geq = "≥",
  le = "≤",
  ge = "≥",
  neq = "≠",
  ne = "≠",
  approx = "≈",
  equiv = "≡",
  sim = "∼",
  propto = "∝",
  infty = "∞",
  partial = "∂",
  nabla = "∇",
  sum = "∑",
  prod = "∏",
  int = "∫",
  sqrt = "√",
  cdots = "⋯",
  ldots = "…",
  dots = "…",
  deg = "°",
  degree = "°",
  copy = "©",
  reg = "®",
  trade = "™",
  euro = "€",
  pound = "£",
  yen = "¥",
  sect = "§",
  para = "¶",
  dag = "†",
  ddag = "‡",
  checkmark = "✓",
  ["in"] = "∈",
  notin = "∉",
  subset = "⊂",
  supset = "⊃",
  cup = "∪",
  cap = "∩",
  forall = "∀",
  exists = "∃",
  emptyset = "∅",
  land = "∧",
  lor = "∨",
  neg = "¬",
  ell = "ℓ",
  hbar = "ℏ",
  angle = "∠",
}

local superscripts = {
  ["0"] = "⁰",
  ["1"] = "¹",
  ["2"] = "²",
  ["3"] = "³",
  ["4"] = "⁴",
  ["5"] = "⁵",
  ["6"] = "⁶",
  ["7"] = "⁷",
  ["8"] = "⁸",
  ["9"] = "⁹",
  ["+"] = "⁺",
  ["-"] = "⁻",
  ["="] = "⁼",
  ["("] = "⁽",
  [")"] = "⁾",
  a = "ᵃ",
  b = "ᵇ",
  c = "ᶜ",
  d = "ᵈ",
  e = "ᵉ",
  f = "ᶠ",
  g = "ᵍ",
  h = "ʰ",
  i = "ⁱ",
  j = "ʲ",
  k = "ᵏ",
  l = "ˡ",
  m = "ᵐ",
  n = "ⁿ",
  o = "ᵒ",
  p = "ᵖ",
  r = "ʳ",
  s = "ˢ",
  t = "ᵗ",
  u = "ᵘ",
  v = "ᵛ",
  w = "ʷ",
  x = "ˣ",
  y = "ʸ",
  z = "ᶻ",
}

local subscripts = {
  ["0"] = "₀",
  ["1"] = "₁",
  ["2"] = "₂",
  ["3"] = "₃",
  ["4"] = "₄",
  ["5"] = "₅",
  ["6"] = "₆",
  ["7"] = "₇",
  ["8"] = "₈",
  ["9"] = "₉",
  ["+"] = "₊",
  ["-"] = "₋",
  ["="] = "₌",
  ["("] = "₍",
  [")"] = "₎",
  a = "ₐ",
  e = "ₑ",
  h = "ₕ",
  i = "ᵢ",
  j = "ⱼ",
  k = "ₖ",
  l = "ₗ",
  m = "ₘ",
  n = "ₙ",
  o = "ₒ",
  p = "ₚ",
  r = "ᵣ",
  s = "ₛ",
  t = "ₜ",
  u = "ᵤ",
  v = "ᵥ",
  x = "ₓ",
}

---@class OrgPresentSymbol
---@field first integer byte where what is written starts
---@field last integer byte where it ends
---@field text string what it stands for

-- Entities (`\alpha`, `\to`), sub- and superscripts written with braces
-- (`H_{2}O`, `m^{2}`), and a `\\` at the end of a line, each with what shows in
-- its place. A script with a character that has no small form is left
-- as written, and so is an underscore with no brace: `snake_case` stays.
---@param line string
---@return OrgPresentSymbol[]
function M.symbols(line)
  local out = {}
  local at = 1
  while at <= #line do
    local name, braces = line:match("^\\(%a+)({?}?)", at)
    local script, inner = line:match("^([_^]){([^{}]+)}", at)
    if name and entities[name] then
      local keep = braces == "{}" and 2 or 0
      out[#out + 1] = { first = at, last = at + #name + keep, text = entities[name] }
      at = at + #name + keep + 1
    elseif script and at > 1 and line:sub(at - 1, at - 1):match("[%w%)%]}]") then
      local map = script == "^" and superscripts or subscripts
      local small = {}
      for char in inner:gmatch(".") do
        small[#small + 1] = map[char]
      end
      if #small == #inner then
        out[#out + 1] = { first = at, last = at + #inner + 2, text = table.concat(small) }
        at = at + #inner + 3
      else
        at = at + 1
      end
    elseif line:match("^\\\\%s*$", at) then
      out[#out + 1] = { first = at, last = at + 1, text = "" }
      at = at + 2
    else
      at = at + 1
    end
  end
  return out
end

-- The line as it reads once links show only their text and symbols are written
-- as what they stand for.
---@param line string
---@return string
function M.pretty(line)
  local text = M.unlink(line)
  local out, from = {}, 1
  for _, symbol in ipairs(M.symbols(text)) do
    out[#out + 1] = text:sub(from, symbol.first - 1)
    out[#out + 1] = symbol.text
    from = symbol.last + 1
  end
  out[#out + 1] = text:sub(from)
  return table.concat(out)
end

function M.plain(text)
  local out, from = {}, 1
  for _, span in ipairs(M.spans(text)) do
    out[#out + 1] = text:sub(from, span.first - 1)
    out[#out + 1] = text:sub(span.first + 1, span.last - 1)
    from = span.last + 1
  end
  out[#out + 1] = text:sub(from)
  return table.concat(out)
end

-- A `#+KEY: value` line, as lowercase key and value, or nil when it is not one.
---@param line string
---@return string? key
---@return string? value
function M.keyword(line)
  local key, value = line:match("^%s*#%+([%w_]+):%s*(.-)%s*$")
  return key and key:lower(), value
end

return M
