local T = require("helpers")

T.case("slides", function()
  local parse = require("org-present.slides").parse
  local slides, deck = parse({
    "#+TITLE: The deck",
    "#+AUTHOR: Me",
    "",
    "* One :tag:",
    ":PROPERTIES:",
    ":ID: 1",
    ":END:",
    "",
    "#+NAME: block",
    "text",
    "** Sub",
    "#+begin_src lua",
    "#+end_src",
    "",
    "* COMMENT Draft",
    "hidden",
    "* Hidden :a:noexport:",
    "hidden",
    "* Two",
  })
  T.eq("present: #+TITLE names the deck", deck, "The deck")
  T.eq(
    "present: a cover, then one slide per level-1 headline left in",
    vim.tbl_map(function(s)
      return { s.title, s.row, s.cover or false }
    end, slides),
    { { "The deck", 1, true }, { "One", 4, false }, { "Two", 19, false } }
  )
  T.eq("present: the cover shows the author", slides[1].meta[1], "Me")
  T.eq(
    "present: no drawers, keywords or edge blanks; blocks kept",
    slides[2].steps,
    { { "text", "** Sub", "#+begin_src lua", "#+end_src" } }
  )
  T.eq("present: no #+TITLE, no cover", #parse({ "* Only" }), 1)
  T.eq(
    "present: a :WORD: line with no :END: is text, not a drawer",
    parse({ "* Only", ":note:", "text" })[1].steps,
    { { ":note:", "text" } }
  )
  T.eq("present: no headline, no slides", #parse({ "text" }), 0)
  local paced = parse({
    "* Paced",
    ":NOTES:",
    "  Say hello.",
    ":END:",
    "one",
    "#+PAUSE",
    "two",
    "#+pause",
    "three",
  })[1]
  T.eq("present: a :NOTES: drawer is the speaker notes, not the slide", paced.notes, {
    "Say hello.",
  })
  T.eq("present: #+PAUSE splits a slide into steps that add up", paced.steps, {
    { "one" },
    { "one", "two" },
    { "one", "two", "three" },
  })
  local deep = parse({ "* Part", "intro", "** A", "a", "*** detail", "** B", "* Next", "** C" }, 2)
  T.eq(
    "present: at level 2 each ** is a slide, deeper headlines its content",
    vim.tbl_map(function(slide)
      return { slide.title, slide.steps[1] }
    end, deep),
    { { "A", { "a", "*** detail" } }, { "B", {} }, { "C", {} } }
  )
end)

T.case("slide titles from headlines", function()
  local title = require("org-present.slides").title
  T.eq(
    "present: a TODO keyword, priority and cookie are left out",
    title("TODO [#A] Ship it [1/3]"),
    "Ship it"
  )
  T.eq("present: a percent cookie too", title("DONE Ship it [50%]"), "Ship it")
  T.eq("present: a capital word that is no keyword stays", title("API design"), "API design")
  T.eq(
    "present: a link shows its description",
    title("See [[https://x.org][the site]]"),
    "See the site"
  )
  T.eq("present: a bare link shows its target", title("[[https://x.org]]"), "https://x.org")
  T.eq("present: emphasis keeps its words", title("The *bold* /move/"), "The bold move")
  T.eq(
    "present: a TODO COMMENT headline is left out",
    #require("org-present.slides").parse({ "* TODO COMMENT draft", "x" }),
    0
  )
end)

T.case("emphasis", function()
  local markup = require("org-present.markup")
  local function kinds(line)
    return vim.tbl_map(function(span)
      return line:sub(span.first, span.last) .. ":" .. span.kind
    end, markup.spans(line))
  end
  T.eq(
    "present: each marker and its kind",
    kinds("*b* /i/ _u_ =v= ~c~ +s+"),
    { "*b*:bold", "/i/:italic", "_u_:underline", "=v=:verbatim", "~c~:code", "+s+:strikethrough" }
  )
  T.eq("present: a marker inside a word is text", kinds("snake_case_name a/b/c 2+2=4"), {})
  T.eq("present: a marker before a space is no emphasis", kinds("a * b * c"), {})
  T.eq(
    "present: emphasis next to punctuation",
    kinds("(*yes*), =x=."),
    { "*yes*:bold", "=x=:verbatim" }
  )
  T.eq("present: a URL is text", kinds("https://x.org/a/b"), {})
  T.eq("present: plain text keeps the words", markup.plain("a *b* c"), "a b c")
end)

T.case("slide titles and the footer", function()
  local draw = require("org-present.draw")
  local band = draw.band({ "Hi" }, "Title", 20)
  local function text(row)
    return table.concat(vim.tbl_map(function(chunk)
      return chunk[1]
    end, row))
  end
  T.eq("present: a title is a band with a row of padding above and below", #band, 4)
  T.eq("present: the band is centered, the title in its middle", text(band[2]), "        Hi   ▌")
  T.eq("present: no shadow beside the band's first row", band[1][3][1], " ")
  T.eq(
    "present: a shadow under the band, one cell to the right",
    text(band[4]),
    "      ▀▀▀▀▀▀▀▘"
  )
  T.eq(
    "present: a title wider than the slide breaks between words",
    draw.wrap("One two three", 8),
    { "One two", "three" }
  )
  T.eq(
    "present: a long line breaks between words, under its bullet",
    draw.reflow(
      { "- one two three four", "#+begin_src lua", "a long line of code stays", "#+end_src" },
      12
    ),
    { "- one two", "  three four", "#+begin_src lua", "a long line of code stays", "#+end_src" }
  )
  T.eq("present: the clock in minutes", draw.clock(65), "01:05")
  T.eq("present: and in hours", draw.clock(3725), "1:02:05")
  local function footer(o)
    local chunks = draw.footer(vim.tbl_extend("force", {
      index = 2,
      total = 4,
      step = 1,
      steps = 1,
      elapsed = 65,
      width = 60,
    }, o or {}))
    return table.concat(vim.tbl_map(function(chunk)
      return chunk[1]
    end, chunks))
  end
  T.eq("present: the footer starts with the clock", footer():sub(1, 7), " 01:05 ")
  T.eq("present: and ends counting the slides", footer():sub(-7), " 2 / 4 ")
  T.eq("present: the footer fits between the corners", vim.fn.strdisplaywidth(footer()), 58)
  T.eq(
    "present: with steps, notes and more below, still",
    vim.fn.strdisplaywidth(footer({ step = 2, steps = 3, notes = true, more = "↓" })),
    58
  )
  T.eq(
    "present: the steps as dots, notes and more below marked",
    footer({ step = 2, steps = 3, notes = true, more = "↓" }):match("↓ .*✎ .*●●○")
      ~= nil,
    true
  )
  T.eq("present: the bar is full on the last slide", footer({ index = 4 }):match("─"), nil)
end)

T.case("code output on a slide", function()
  local draw = require("org-present.draw")
  local rows = draw.output({ { { "hello", "Ok" } }, { { "", "Ok" } } }, 12)
  T.eq("present: output sits in the panel under a row of air, trailing blanks dropped", rows, {
    {
      { "  ", "OrgPresentCode" },
      { "", nil },
      { "          ", "OrgPresentCode" },
      { "▌", "OrgPresentShadow" },
    },
    {
      { "  ", "OrgPresentCode" },
      { "hello", "Ok" },
      { "     ", "OrgPresentCode" },
      { "▌", "OrgPresentShadow" },
    },
  })
  T.eq(
    "present: output wider than the panel ends in an ellipsis",
    draw.output({ { { "abcdefghijklmno", "Ok" } } }, 12)[2][2][1],
    "abcdefghi…"
  )
  T.eq("present: nothing printed, no row of air", draw.output({}, 12), {})
  T.eq(
    "present: while it runs, a mark that turns and then the seconds",
    { draw.running(0, 0), draw.running(11, 3) },
    { "⠋ running", "⠙ running 3s" }
  )
end)

T.case("slide images", function()
  local draw = require("org-present.draw")
  T.eq("present: what is centered gets half the room left over", draw.indent(10, 41), 15)
  T.eq("present: what is wider than the room starts at the edge", draw.indent(50, 40), 0)
  local image = draw.image
  T.eq(
    "present: a file link to a picture, beside the deck",
    image("[[file:a.png]]", "/d"),
    "/d/a.png"
  )
  T.eq(
    "present: a bare link with a description",
    image("  [[./b/c.JPG][shot]]", "/d"),
    "/d/b/c.JPG"
  )
  T.eq("present: an absolute path stays", image("[[file:/x/y.webp]]", "/d"), "/x/y.webp")
  T.eq("present: a link to something else is text", image("[[file:notes.org]]", "/d"), nil)
  T.eq("present: a picture inside a sentence is text", image("see [[file:a.png]]", "/d"), nil)
end)

T.case("slide blocks", function()
  local lines = {
    "** Sub",
    "- [X] done",
    "  - nested",
    "#+begin_src lua",
    "x = 1",
    "#+end_src",
    "#+begin_quote",
    "said",
    "#+end_quote",
    "| a |",
    "|---|",
    "| b |",
    "[[file:pic.png]]",
    "a *bold* word",
    "#+begin_src lua",
    "local this_line_is_far_too_long_for_the_panel = 1",
    "#+end_src",
  }
  local buf = vim.api.nvim_create_buf(false, true)
  vim.api.nvim_buf_set_lines(buf, 0, -1, false, lines)
  local ns = vim.api.nvim_create_namespace("test_org_present")
  local images, panels, stops = require("org-present.draw").decorate(buf, ns, lines, 1, 40, "/deck")
  T.eq("present: each block is a stop for Tab, at its first line inside", stops, {
    { row = 5, last = 6 },
    { row = 8, last = 9 },
    { row = 10, last = 12 },
    { row = 13, last = 13 },
    { row = 16, last = 17 },
  })
  T.eq("present: each code panel is handed over with its rows and width", panels[1], {
    from = 4,
    to = 6,
    w = 24,
    lang = "lua",
  })
  local rows = {}
  for _, m in ipairs(vim.api.nvim_buf_get_extmarks(buf, ns, 0, -1, { details = true })) do
    local row = rows[m[2] + 1] or { text = "", hidden = false }
    rows[m[2] + 1] = row
    for _, chunk in ipairs(m[4].virt_text or {}) do
      row.text = row.text .. chunk[1]
    end
    for _, line in ipairs(m[4].virt_lines or {}) do
      for _, chunk in ipairs(line) do
        row.below = (row.below or "") .. chunk[1]
      end
    end
    row.hidden = row.hidden or m[4].conceal ~= nil
    row.hl = row.hl or m[4].hl_group
  end
  T.eq("present: a level-2 headline trades its stars for a diamond", rows[1], {
    text = "◆ ",
    hidden = true,
  })
  T.eq("present: a ticked box is a check mark after a bullet", rows[2].text, "•✔")
  T.eq("present: a nested item gets a hollow bullet", rows[3].text, "◦")
  T.eq("present: a code block's first line is its language", vim.trim(rows[4].text), "lua")
  T.eq("present: and its fences are hidden", rows[4].hidden and rows[6].hidden, true)
  T.eq("present: code sits on a panel with a shadow on its right", {
    rows[5].hl,
    rows[5].text:sub(-3),
  }, { "OrgPresentCode", "▌" })
  T.eq("present: and a shadow below it", vim.trim(rows[6].below):sub(-3), "▘")
  T.eq("present: a quote gets a bar", rows[8].text, "▌ ")
  T.eq("present: its fences too, hidden", { rows[7].text, rows[7].hidden }, { "▌ ", true })
  T.eq("present: a table's header row stands out", rows[10].hl, "OrgPresentTableHead")
  T.eq("present: and its rule fades", rows[11].hl, "OrgPresentTableRule")
  T.eq("present: its other rows are left to orgmode", rows[12], nil)
  T.eq("present: a picture's line is hidden and handed over", {
    rows[13].hidden,
    images,
  }, { true, { { row = 13, path = "/deck/pic.png", width = 16 } } })
  T.eq("present: emphasis hides its markers and keeps its color", rows[14], {
    text = "",
    hidden = true,
    hl = "@org.bold",
  })
  T.eq("present: a code line wider than the panel ends in an ellipsis", {
    rows[16].hidden,
    rows[16].text:find("…▌", 1, true) ~= nil,
  }, { true, true })
end)

T.case("present options", function()
  local configure = require("org-present.config")
  local config = configure.merge({ width = 80, keys = { next = { "j" } } })
  T.eq("present: an option replaces its default", config.width, 80)
  T.eq("present: a key list replaces only its action's", { config.keys.next, config.keys.prev }, {
    { "j" },
    configure.defaults.keys.prev,
  })
  local function failure(opts)
    local ok, err = pcall(configure.merge, opts)
    return not ok and tostring(err) or nil
  end
  T.eq(
    "present: a misspelled option is named",
    failure({ widht = 80 }),
    'org-present: unknown option "widht"'
  )
  T.eq(
    "present: an unknown action is named",
    failure({ keys = { jump = { "j" } } }),
    'org-present: unknown action "jump" in keys'
  )
  T.eq(
    "present: keys must be a list",
    failure({ keys = { next = "j" } }),
    "org-present: keys.next must be a list of keys"
  )
  T.eq("present: a wrong type is refused", failure({ width = "wide" }) ~= nil, true)
end)

T.case("large titles", function()
  local lettering = require("org-present.lettering")
  local cell = { width = 16, height = 36, scale = 2 }
  local spec = {
    text = "How it works",
    font = "/fonts/Mono.ttf",
    fg = 0xff79c6,
    bg = 0x282a36,
    rows = 3,
    cell = cell,
  }
  local args = lettering.args(spec, "/out.png")
  T.eq("present: the picture is the text, in its colors and font", {
    args[1],
    args[3],
    args[5],
    args[7],
    args[10],
  }, { "magick", "#282a36", "#ff79c6", "/fonts/Mono.ttf", "label:@-" })
  for _, title in ipairs({ "Uso %w e %h", "@/etc/hosts" }) do
    T.eq(
      ("present: %q reaches magick as text, not as escapes or a file to read"):format(title),
      vim.tbl_contains(
        lettering.args(vim.tbl_extend("force", spec, { text = title }), "/o.png"),
        function(arg)
          return arg:find(title, 1, true) ~= nil
        end,
        { predicate = true }
      ),
      false
    )
  end
  T.eq("present: its font fills about 60% of the rows' height", args[9], "66")
  T.eq(
    "present: it is a whole number of cells wide and exactly the rows tall",
    args[14],
    "%[fx:ceil(w/16)*16]x108"
  )
  T.eq("present: and written where asked", args[#args], "/out.png")
  T.eq(
    "present: a monospace character takes about 2.5 cells at 3 rows",
    lettering.columns(3, cell),
    66 * 0.6 / 16
  )
  local path = lettering.path(spec)
  T.eq(
    "present: a picture is kept in Neovim's cache",
    vim.startswith(path, vim.fn.stdpath("cache")),
    true
  )
  T.eq(
    "present: by what it shows",
    path == lettering.path(vim.tbl_extend("force", spec, { text = "Other" })),
    false
  )
  T.eq("present: no snacks.nvim, no large titles", lettering.ready(), false)
  T.eq(
    "present: title_font is an option",
    require("org-present.config").merge({ title_font = "/f.ttf" }).title_font,
    "/f.ttf"
  )
  T.eq(
    "present: a heading's text, without stars, keyword and tags",
    { require("org-present.slides").heading("** TODO The *fix* :work:") },
    { 2, "The fix" }
  )
  T.eq("present: a line that is no heading", require("org-present.slides").heading("text"), nil)

  local made, calls, stdin = {}, 0, {}
  T.stub(vim, "system", function(cmd, opts, done)
    calls = calls + 1
    stdin[#stdin + 1] = opts.stdin
    local fail = opts.stdin == "Broken"
    if not fail then
      vim.fn.writefile({ "png" }, cmd[#cmd])
    end
    done({ code = fail and 1 or 0 })
    return {}
  end)
  local dir = vim.fn.tempname()
  T.stub(vim.fn, "stdpath", function()
    return dir
  end)
  local fresh = vim.tbl_extend("force", spec, { text = "Fresh" })
  T.eq(
    "present: a picture not made yet is not there at once",
    lettering.get(fresh, function(p)
      made[#made + 1] = p
    end),
    nil
  )
  vim.wait(1000, function()
    return #made > 0
  end)
  T.eq("present: once made, the caller is told where", made[1], lettering.path(fresh))
  T.eq("present: the text goes to magick on its input", stdin[1], "Fresh")
  T.eq(
    "present: and it is found at once next time, made only once",
    { lettering.get(fresh), calls },
    { made[1], 1 }
  )
  local broken = vim.tbl_extend("force", spec, { text = "Broken" })
  lettering.get(broken, function(p)
    made[#made + 1] = p or "failed"
  end)
  vim.wait(1000, function()
    return #made > 1
  end)
  T.eq("present: a picture that cannot be made is reported", made[2], "failed")
  lettering.get(broken)
  T.eq("present: and not tried again", calls, 2)
  T.eq("present: clearing the cache removes its pictures", lettering.clear(), 1)
  T.eq("present: and the folder", vim.uv.fs_stat(lettering.dir()), nil)
  lettering.get(broken)
  T.eq("present: and forgets what failed, to try it again", calls, 3)
end)

T.case("the font for large titles", function()
  local lettering = require("org-present.lettering")
  local file = vim.fn.tempname() .. ".ttf"
  vim.fn.writefile({ "font" }, file)
  local asked = {}
  T.stub(vim.fn, "executable", function()
    return 1
  end)
  T.stub(vim, "system", function(cmd)
    asked[#asked + 1] = cmd[#cmd]
    return {
      wait = function()
        return { code = 0, stdout = "Test Mono,Test Mono NF\n" .. file }
      end,
    }
  end)
  T.eq("present: a font file is used as it is", lettering.font(file), file)
  T.eq("present: a file that is not there is no font", lettering.font("/no/such/font.ttf"), nil)
  T.eq("present: and is not looked up by name", asked, {})
  T.eq("present: no font set asks fontconfig for monospace bold", lettering.font(""), file)
  T.eq("present: a name is asked of fontconfig", lettering.font("Test Mono:bold"), file)
  T.eq("present: by any of the names fontconfig gives it", lettering.font("testmono nf"), file)
  T.eq(
    "present: a font fontconfig does not have is no font, not the one it offers instead",
    lettering.font("Other Mono:bold"),
    nil
  )
  lettering.font("")
  T.eq(
    "present: once each",
    asked,
    { "monospace:bold", "Test Mono:bold", "testmono nf", "Other Mono:bold" }
  )
  local cache = vim.fn.tempname()
  T.stub(vim.fn, "stdpath", function()
    return cache
  end)
  lettering.clear()
  lettering.font("")
  T.eq("present: until the cache is cleared", asked[#asked], "monospace:bold")
  T.eq("present: which :OrgPresentClearCache does", vim.fn.exists(":OrgPresentClearCache"), 2)
  T.stub(package.loaded, "snacks", { image = {} })
  T.eq(
    "present: a snacks.nvim that cannot tell the terminal, no large titles",
    lettering.ready(),
    false
  )

  local configure = require("org-present.config")
  T.eq("present: titles are large unless asked", configure.merge().titles, "large")
  T.eq("present: or text", configure.merge({ titles = "text" }).titles, "text")
  local ok, err = pcall(configure.merge, { titles = "huge" })
  T.eq("present: and nothing else", { ok, err }, {
    false,
    'org-present: titles must be "large" or "text", not "huge"',
  })
end)

T.case("large title colors", function()
  local colors = require("org-present.colors")
  vim.api.nvim_set_hl(0, "OrgPresentTitle", { fg = 0x000000, bg = 0xff79c6 })
  colors.apply({})
  T.eq(
    "present: a large title takes the band's color",
    vim.api.nvim_get_hl(0, { name = "OrgPresentBigTitle" }).fg,
    0xff79c6
  )
  colors.apply({ big_title = { fg = 0x50fa7b } })
  T.eq(
    "present: unless set itself",
    vim.api.nvim_get_hl(0, { name = "OrgPresentBigTitle" }).fg,
    0x50fa7b
  )
end)

T.case("present colors from the theme", function()
  local colors = require("org-present.colors")
  T.eq("present: mixing halfway", colors.mix(0x000000, 0xffffff, 0.5), 0x808080)
  T.eq("present: a short group name", colors.group("quote_text"), "OrgPresentQuoteText")
  T.eq("present: a full group name stays", colors.group("OrgPresentTitle"), "OrgPresentTitle")
  local function luma(c)
    return math.floor(c / 65536) % 256 + math.floor(c / 256) % 256 + c % 256
  end
  for _, theme in ipairs({ { "dark", 0x14161b }, { "light", 0xffffff } }) do
    T.stub(vim.o, "background", theme[1])
    T.stub(vim.api, "nvim_get_hl", function(_, opts)
      return opts.name == "Normal" and { fg = 0x808080, bg = theme[2] } or {}
    end)
    local palette = colors.palette()
    T.eq(
      "present: on a "
        .. theme[1]
        .. " theme the panel is darker than the slide, the shadow darker still",
      luma(theme[2]) > luma(palette.OrgPresentCode.bg)
        and luma(palette.OrgPresentCode.bg) > luma(palette.OrgPresentShadow.fg),
      true
    )
    T.eq(
      "present: and the title band takes the slide's background as text",
      palette.OrgPresentTitle.fg,
      theme[2]
    )
  end
end)

T.case("present runners", function()
  local run = require("org-present.run")
  local result
  run.exec(run.builtin.lua, "print('a', 1)", { dir = "/", lang = "lua" }, function(r)
    result = r
  end)
  T.eq(
    "present: Lua runs inside Neovim, print is its output",
    result,
    { code = 0, stdout = "a\t1", stderr = "" }
  )
  run.exec(run.builtin.lua, "error('boom')", { dir = "/", lang = "lua" }, function(r)
    result = r
  end)
  T.eq("present: a Lua error fails", { result.code, result.stderr:match("boom") }, { 1, "boom" })
  run.exec({ "no-such-program-here" }, "x", { dir = "/", lang = "x" }, function(r)
    result = r
  end)
  T.eq(
    "present: a missing program says so",
    result,
    { code = 127, stderr = "no-such-program-here is not installed" }
  )
  result = nil
  run.exec({ "sh", "-c" }, "echo out; echo err >&2; exit 3", { dir = "/", lang = "sh" }, function(r)
    result = r
  end)
  vim.wait(5000, function()
    return result ~= nil
  end)
  T.eq(
    "present: a command's output, errors and code",
    result,
    { code = 3, stdout = "out\n", stderr = "err\n" }
  )
  T.eq("present: output lines, errors in their color", run.lines(result), {
    { "out", "OrgPresentOutput" },
    { "err", "OrgPresentError" },
  })
  T.eq(
    "present: terminal colors are dropped",
    run.lines({ code = 0, stdout = "\27[31mred\27[0m" }),
    {
      { "red", "OrgPresentOutput" },
    }
  )
  T.eq(
    "present: success with nothing printed",
    run.lines({ code = 0 }),
    { { "✓", "OrgPresentOutput" } }
  )
  T.eq(
    "present: a runner set to false is gone, another added",
    { run.runners({ bash = false, go = { "go" } }).bash, run.runners({ go = { "go" } }).go },
    { nil, { "go" } }
  )
end)

T.case("present custom blocks", function()
  local lines = { "#+begin_src mermaid", "graph", "#+end_src", "#+begin_src lua", "x", "#+end_src" }
  local buf = vim.api.nvim_create_buf(false, true)
  vim.api.nvim_buf_set_lines(buf, 0, -1, false, lines)
  local seen
  local _, panels = require("org-present.draw").decorate(
    buf,
    vim.api.nvim_create_namespace("test_custom"),
    lines,
    1,
    40,
    "/",
    {
      mermaid = function(block)
        seen = { block.from, block.to, block.kind, block.lang }
        return true
      end,
    },
    { [4] = 30 }
  )
  T.eq(
    "present: a block handler gets its block and draws it instead",
    seen,
    { 1, 3, "src", "mermaid" }
  )
  T.eq("present: only the other block is a panel, wide enough for its output", panels, {
    { from = 4, to = 6, w = 30, lang = "lua" },
  })
end)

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
