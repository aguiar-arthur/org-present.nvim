local T = require("helpers")

T.case("typesetting formulas", function()
  local typeset = require("org-present.machine.typeset")
  local cell = { width = 16, height = 36, scale = 2 }
  local spec = { tex = "E = mc^2", display = false, fg = 0xf8f8f2, cell = cell }
  local source = typeset.source(spec)
  T.eq("in the theme's color", source:find("\\color[HTML]{F8F8F2}", 1, true) ~= nil, true)
  T.eq("as inline math", source:find("\n$E = mc^2$\n", 1, true) ~= nil, true)
  local display = vim.tbl_extend("force", spec, { display = true })
  T.eq(
    "a display formula in display style",
    typeset.source(display):find("$\\displaystyle E = mc^2$", 1, true) ~= nil,
    true
  )
  local env =
    vim.tbl_extend("force", display, { tex = "\\begin{align}a\\end{align}", env = "align" })
  T.eq(
    "an environment as written",
    typeset.source(env):find("\n\\begin{align}a\\end{align}\n", 1, true) ~= nil,
    true
  )
  local args = typeset.args(spec, "/f.pdf", "/out.png")
  T.eq("drawn so 12pt is 80% of a row", { args[2], args[3], args[4] }, {
    "-density",
    "172",
    "/f.pdf[0]",
  })
  T.eq("one row tall, whole cells wide", {
    args[8],
    args[14],
  }, { "x36>", "%[fx:ceil(w/16)*16]x36" })
  T.eq("one pixel is one", { args[#args - 1], args[#args] }, { "192", "/out.png" })
  local tall = typeset.args(display, "/f.pdf", "/out.png")
  T.eq("a display formula is the rows it needs, a row's size", {
    tall[3],
    tall[12],
  }, { "216", "%[fx:ceil((w+32)/16)*16]x%[fx:ceil(h/36)*36]" })
  T.eq("each formula has its picture", typeset.path(spec) == typeset.path(display), false)
  local large = vim.tbl_extend("force", display, { scale = 1.5 })
  T.eq(
    "a larger display formula is drawn at a larger density",
    typeset.args(large, "/f.pdf", "/out.png")[3],
    "324"
  )
  T.eq(
    "and kept apart from the one at the text's size",
    typeset.path(large) == typeset.path(display),
    false
  )
  T.eq(
    "a scale of one is the text's size, and its pictures stay",
    typeset.path(vim.tbl_extend("force", display, { scale = 1 })),
    typeset.path(display)
  )

  local tools = {}
  T.stub(vim.fn, "executable", function(name)
    return tools[name] and 1 or 0
  end)
  T.eq("no LaTeX, no pictures of formulas", typeset.ready(), false)
  T.eq("and none asked for", typeset.get(spec), nil)
  tools = { tectonic = true }
  T.eq("tectonic does", typeset.engine()[1], "tectonic")
  tools = { tectonic = true, pdflatex = true, magick = true }
  T.eq("pdflatex first, and never with shell escape", {
    typeset.engine()[1],
    typeset.engine()[2],
  }, { "pdflatex", "-no-shell-escape" })

  local png = vim.fn.tempname() .. ".png"
  local file = assert(io.open(png, "wb"))
  file:write("\137PNG\r\n\26\n\0\0\0\13IHDR\0\0\1\64\0\0\0\36")
  file:close()
  T.eq("a picture's size from its header", typeset.size(png), { width = 320, height = 36 })
  T.eq("none for a file that is not there", typeset.size("/no/such.png"), nil)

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
  typeset.get(spec, function(path)
    made = path
  end)
  vim.wait(1000, function()
    return made ~= nil
  end)
  T.eq("LaTeX makes the PDF, in a folder of its own", ran[1][1], "pdflatex")
  T.eq("from the formula's document", table.concat(ran[1][2], "\n") .. "\n", typeset.source(spec))
  T.eq("then magick the picture, kept in the cache", {
    ran[2][1],
    made,
    typeset.get(spec),
  }, { "magick", typeset.path(spec), typeset.path(spec) })
  require("org-present.machine.inscribe").clear()
end)
