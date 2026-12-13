local T = require("helpers")

T.case("LaTeX formulas", function()
  local latex = require("org-present.latex")
  local function inline(line)
    return vim.tbl_map(function(span)
      return span.tex
    end, latex.inline(line))
  end
  T.eq("present: $…$ and \\(…\\) in a line", inline("E $E = mc^2$, and \\(a+b\\)."), {
    "E = mc^2",
    "a+b",
  })
  T.eq(
    "present: a span of bytes, delimiters included",
    latex.inline("x $a$ y")[1],
    { first = 3, last = 5, tex = "a" }
  )
  T.eq("present: prices are no formula", inline("costs $5 and $10 today"), {})
  T.eq("present: nor an escaped dollar", inline("only \\$5 $x$"), { "x" })
  T.eq("present: nor one in code or verbatim", inline("~$HOME~ and =$a$= but $b$"), { "b" })
  T.eq("present: nor $$ in a line", inline("a $$x$$ b"), {})
  T.eq("present: nor a closing $ followed by a letter", inline("$x$y"), {})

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
  T.eq("present: \\[…\\] on one row", { latex.block(rows, 1) }, { 1, "x^2" })
  T.eq("present: $$ over rows", { latex.block(rows, 2) }, { 4, "a + b" })
  T.eq(
    "present: a math environment, whole",
    { latex.block(rows, 5) },
    { 7, "\\begin{align}\na &= b\n\\end{align}", "align" }
  )
  T.eq("present: another environment is text", latex.block(rows, 8), nil)
  T.eq("present: one never closed is text", latex.block(rows, 9), nil)
  T.eq("present: text is no formula", latex.block(rows, 3), nil)

  for tex, text in pairs({
    ["E = mc^2"] = "E = mc²",
    ["\\alpha + \\beta \\le \\infty"] = "α + β ≤ ∞",
    ["\\frac{a}{b} + \\frac{a+b}{2}"] = "a/b + (a+b)/2",
    ["x_{i+1} \\cdot \\sqrt{2}"] = "xᵢ₊₁ · √2",
    ["\\sum_{k=1}^{n} k"] = "∑ₖ₌₁ⁿ k",
    ["e^{-x^2}\\,dx"] = "e^(-x²) dx",
    ["\\sin x \\in \\mathbb{R}"] = "sin x ∈ R",
  }) do
    T.eq(("present: %q as text"):format(tex), latex.text(tex), text)
  end

  local cell = { width = 16, height = 36, scale = 2 }
  local spec = { tex = "E = mc^2", display = false, fg = 0xf8f8f2, cell = cell }
  local source = latex.source(spec)
  T.eq("present: in the theme's color", source:find("\\color[HTML]{F8F8F2}", 1, true) ~= nil, true)
  T.eq("present: as inline math", source:find("\n$E = mc^2$\n", 1, true) ~= nil, true)
  local display = vim.tbl_extend("force", spec, { display = true })
  T.eq(
    "present: a display formula in display style",
    latex.source(display):find("$\\displaystyle E = mc^2$", 1, true) ~= nil,
    true
  )
  local env =
    vim.tbl_extend("force", display, { tex = "\\begin{align}a\\end{align}", env = "align" })
  T.eq(
    "present: an environment as written",
    latex.source(env):find("\n\\begin{align}a\\end{align}\n", 1, true) ~= nil,
    true
  )
  local args = latex.args(spec, "/f.pdf", "/out.png")
  T.eq("present: drawn so 12pt is 80% of a row", { args[2], args[3], args[4] }, {
    "-density",
    "172",
    "/f.pdf[0]",
  })
  T.eq("present: one row tall, whole cells wide", {
    args[8],
    args[14],
  }, { "x36>", "%[fx:ceil(w/16)*16]x36" })
  T.eq("present: one pixel is one", { args[#args - 1], args[#args] }, { "192", "/out.png" })
  local tall = latex.args(display, "/f.pdf", "/out.png")
  T.eq("present: a display formula is the rows it needs, a row's size", {
    tall[3],
    tall[12],
  }, { "216", "%[fx:ceil((w+32)/16)*16]x%[fx:ceil(h/36)*36]" })
  T.eq("present: each formula has its picture", latex.path(spec) == latex.path(display), false)
  local large = vim.tbl_extend("force", display, { scale = 1.5 })
  T.eq(
    "present: a larger display formula is drawn at a larger density",
    latex.args(large, "/f.pdf", "/out.png")[3],
    "324"
  )
  T.eq(
    "present: and kept apart from the one at the text's size",
    latex.path(large) == latex.path(display),
    false
  )
  T.eq(
    "present: a scale of one is the text's size, and its pictures stay",
    latex.path(vim.tbl_extend("force", display, { scale = 1 })),
    latex.path(display)
  )

  local tools = {}
  T.stub(vim.fn, "executable", function(name)
    return tools[name] and 1 or 0
  end)
  T.eq("present: no LaTeX, no pictures of formulas", latex.ready(), false)
  T.eq("present: and none asked for", latex.get(spec), nil)
  tools = { tectonic = true }
  T.eq("present: tectonic does", latex.engine()[1], "tectonic")
  tools = { tectonic = true, pdflatex = true, magick = true }
  T.eq("present: pdflatex first, and never with shell escape", {
    latex.engine()[1],
    latex.engine()[2],
  }, { "pdflatex", "-no-shell-escape" })

  local png = vim.fn.tempname() .. ".png"
  local file = assert(io.open(png, "wb"))
  file:write("\137PNG\r\n\26\n\0\0\0\13IHDR\0\0\1\64\0\0\0\36")
  file:close()
  T.eq("present: a picture's size from its header", latex.size(png), { width = 320, height = 36 })
  T.eq("present: none for a file that is not there", latex.size("/no/such.png"), nil)

  local ran, made = {}, nil
  T.stub(vim, "system", function(cmd, opts, done)
    ran[#ran + 1] = { cmd[1], opts.cwd and vim.fn.readfile(opts.cwd .. "/formula.tex") }
    if cmd[1] == "magick" then
      vim.fn.writefile({ "png" }, cmd[#cmd])
    end
    done({ code = 0 })
    return {}
  end)
  local cache = vim.fn.tempname()
  T.stub(vim.fn, "stdpath", function()
    return cache
  end)
  latex.get(spec, function(path)
    made = path
  end)
  vim.wait(1000, function()
    return made ~= nil
  end)
  T.eq("present: LaTeX makes the PDF, in a folder of its own", ran[1][1], "pdflatex")
  T.eq(
    "present: from the formula's document",
    table.concat(ran[1][2], "\n") .. "\n",
    latex.source(spec)
  )
  T.eq("present: then magick the picture, kept in the cache", {
    ran[2][1],
    made,
    latex.get(spec),
  }, { "magick", latex.path(spec), latex.path(spec) })
  require("org-present.lettering").clear()

  T.eq(
    "present: #+STARTUP words",
    require("org-present.slides").startup({ "#+STARTUP: overview NoLatexPreview", "* A" }),
    { overview = true, nolatexpreview = true }
  )
  T.eq("present: math is on unless asked", require("org-present.config").merge().math, true)
  T.eq(
    "present: and must be true or false",
    pcall(require("org-present.config").merge, { math = "yes" }),
    false
  )
end)

T.case("diagrams", function()
  local latex = require("org-present.latex")
  local rows = { "\\begin{tikzpicture}[scale=2]", "  \\draw (0,0) -- (1,1);", "\\end{tikzpicture}" }
  local last, tex, env = latex.block(rows, 1)
  T.eq(
    "present: a tikzpicture is drawn like a display formula",
    { last, env },
    { 3, "tikzpicture" }
  )
  local cell = { width = 16, height = 36, scale = 2 }
  local source = latex.source({
    tex = tex,
    env = env,
    display = true,
    header = "\\usetikzlibrary{calc}",
    fg = 0,
    cell = cell,
  })
  T.eq("present: with its package and the file's headers, not in math mode", {
    source:find("\\usepackage{tikz}", 1, true) ~= nil,
    source:find("\\usetikzlibrary{calc}", 1, true) ~= nil,
    source:find("pgfplots", 1, true),
    source:find("$\\displaystyle", 1, true),
  }, { true, true })
  T.eq(
    "present: and no varwidth, which would cut a wide one off",
    source:find("varwidth", 1, true),
    nil
  )
  source = latex.source({
    tex = "\\begin{tikzpicture}\\begin{axis}\\end{axis}\\end{tikzpicture}",
    env = env,
    display = true,
    fg = 0,
    cell = cell,
  })
  T.eq("present: a chart brings pgfplots", source:find("{pgfplots}", 1, true) ~= nil, true)
  T.eq(
    "present: the file's LaTeX headers, in order",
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
  local latex = require("org-present.latex")
  local source = latex.source({
    tex = "x",
    display = true,
    header = "\\usetikzlibrary{positioning}\n\\pgfplotsset{compat=newest}",
    fg = 0,
    cell = { width = 16, height = 36, scale = 2 },
  })
  local tikz = source:find("\\usepackage{tikz}", 1, true)
  T.eq("present: they bring their packages, so the formula still typesets", {
    tikz ~= nil and tikz < source:find("\\usetikzlibrary", 1, true),
    source:find("\\usepackage{pgfplots}", 1, true) ~= nil,
  }, { true, true })
end)
