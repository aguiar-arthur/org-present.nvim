local T = require("helpers")

T.case("LaTeX formulas", function()
  local latex = require("org-present.latex")
  local typeset = require("org-present.typeset")
  local function inline(line)
    return vim.tbl_map(function(span)
      return span.tex
    end, latex.inline(line))
  end
  T.eq("$…$ and \\(…\\) in a line", inline("E $E = mc^2$, and \\(a+b\\)."), {
    "E = mc^2",
    "a+b",
  })
  T.eq(
    "a span of bytes, delimiters included",
    latex.inline("x $a$ y")[1],
    { first = 3, last = 5, tex = "a" }
  )
  T.eq("prices are no formula", inline("costs $5 and $10 today"), {})
  T.eq("nor an escaped dollar", inline("only \\$5 $x$"), { "x" })
  T.eq("nor one in code or verbatim", inline("~$HOME~ and =$a$= but $b$"), { "b" })
  T.eq("nor $$ in a line", inline("a $$x$$ b"), {})
  T.eq("nor a closing $ followed by a letter", inline("$x$y"), {})

  local rows = {
    "\\[ x^2 \\]",
    "$$",
    "a + b",
    "$$",
    "\\begin{align}",
    "a &= b",
    "\\end{align}",
    "\\begin{tikzpicture}",
    "\\[",
    "open",
  }
  T.eq("\\[…\\] on one row", { latex.block(rows, 1) }, { 1, "x^2" })
  T.eq("$$ over rows", { latex.block(rows, 2) }, { 4, "a + b" })
  T.eq(
    "a math environment, whole",
    { latex.block(rows, 5) },
    { 7, "\\begin{align}\na &= b\n\\end{align}", "align" }
  )
  T.eq("another environment is text", latex.block(rows, 8), nil)
  T.eq("one never closed is text", latex.block(rows, 9), nil)
  T.eq("text is no formula", latex.block(rows, 3), nil)

  for tex, text in pairs({
    ["E = mc^2"] = "E = mc²",
    ["\\alpha + \\beta \\le \\infty"] = "α + β ≤ ∞",
    ["\\frac{a}{b} + \\frac{a+b}{2}"] = "a/b + (a+b)/2",
    ["x_{i+1} \\cdot \\sqrt{2}"] = "xᵢ₊₁ · √2",
    ["\\sum_{k=1}^{n} k"] = "∑ₖ₌₁ⁿ k",
    ["e^{-x^2}\\,dx"] = "e^(-x²) dx",
    ["\\sin x \\in \\mathbb{R}"] = "sin x ∈ R",
  }) do
    T.eq(("%q as text"):format(tex), latex.text(tex), text)
  end

  T.eq(
    "#+STARTUP words",
    require("org-present.slides").startup({ "#+STARTUP: overview NoLatexPreview", "* A" }),
    { overview = true, nolatexpreview = true }
  )
  T.eq("math is on unless asked", require("org-present.config").merge().math, true)
  T.eq(
    "and must be true or false",
    pcall(require("org-present.config").merge, { math = "yes" }),
    false
  )
end)

T.case("diagrams", function()
  local latex = require("org-present.latex")
  local typeset = require("org-present.typeset")
  local rows = { "\\begin{tikzpicture}[scale=2]", "  \\draw (0,0) -- (1,1);", "\\end{tikzpicture}" }
  local last, tex, env = latex.block(rows, 1)
  T.eq("a tikzpicture is drawn like a display formula", { last, env }, { 3, "tikzpicture" })
  local cell = { width = 16, height = 36, scale = 2 }
  local source = typeset.source({
    tex = tex,
    env = env,
    display = true,
    header = "\\usetikzlibrary{calc}",
    fg = 0,
    cell = cell,
  })
  T.eq("with its package and the file's headers, not in math mode", {
    source:find("\\usepackage{tikz}", 1, true) ~= nil,
    source:find("\\usetikzlibrary{calc}", 1, true) ~= nil,
    source:find("pgfplots", 1, true),
    source:find("$\\displaystyle", 1, true),
  }, { true, true })
  T.eq("and no varwidth, which would cut a wide one off", source:find("varwidth", 1, true), nil)
  source = typeset.source({
    tex = "\\begin{tikzpicture}\\begin{axis}\\end{axis}\\end{tikzpicture}",
    env = env,
    display = true,
    fg = 0,
    cell = cell,
  })
  T.eq("a chart brings pgfplots", source:find("{pgfplots}", 1, true) ~= nil, true)
  T.eq(
    "the file's LaTeX headers, in order",
    require("org-present.slides").latex_headers({
      "#+TITLE: T",
      "#+LATEX_HEADER: \\usepackage{tikz-cd}",
      "* A",
      "#+latex_header_extra: \\usetikzlibrary{automata}",
    }),
    "\\usepackage{tikz-cd}\n\\usetikzlibrary{automata}"
  )
end)

T.case("headers for diagrams, on a formula", function()
  local typeset = require("org-present.typeset")
  local source = typeset.source({
    tex = "x",
    display = true,
    header = "\\usetikzlibrary{positioning}\n\\pgfplotsset{compat=newest}",
    fg = 0,
    cell = { width = 16, height = 36, scale = 2 },
  })
  local tikz = source:find("\\usepackage{tikz}", 1, true)
  T.eq("they bring their packages, so the formula still typesets", {
    tikz ~= nil and tikz < source:find("\\usetikzlibrary", 1, true),
    source:find("\\usepackage{pgfplots}", 1, true) ~= nil,
  }, { true, true })
end)

-- Reading formulas out of a slide's text is pure: a test that loads it in a
-- clean Neovim sees which modules it brings along.
T.case("reading formulas brings nothing that draws them", function()
  local root = vim.fn.fnamemodify(debug.getinfo(1, "S").source:sub(2), ":p:h:h")
  local script = vim.fn.tempname() .. ".lua"
  vim.fn.writefile({
    ("package.path = %q .. package.path"):format(root .. "/lua/?.lua;"),
    'require("org-present.latex")',
    "local loaded = {}",
    "for name in pairs(package.loaded) do",
    '  if name:find("^org%-present") then loaded[#loaded + 1] = name end',
    "end",
    "table.sort(loaded)",
    'io.stdout:write(table.concat(loaded, ","))',
  }, script)
  local out = vim.system({ vim.v.progpath, "--headless", "--clean", "-l", script }):wait()
  vim.fn.delete(script)
  T.eq("only the markup it reads", out.stdout, "org-present.latex,org-present.markup")
end)
