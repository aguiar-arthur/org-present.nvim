local T = require("helpers")
local footer = T.footer
local gridmod = require("org-present.pure.grid")
local bar = require("org-present.pure.footer")

T.case("slide titles and the footer", function()
  local draw = require("org-present.pure.draw")
  local band = draw.band({ "Hi" }, "Title", 20)
  local function text(row)
    return table.concat(vim.tbl_map(function(chunk)
      return chunk[1]
    end, row))
  end
  T.eq("a title is a band with a row of padding above and below", #band, 4)
  T.eq("the band is centered, the title in its middle", text(band[2]), "        Hi   ▌")
  T.eq("no shadow beside the band's first row", band[1][3][1], " ")
  T.eq(
    "a shadow under the band, one cell to the right",
    text(band[4]),
    "      ▀▀▀▀▀▀▀▘"
  )
  T.eq(
    "a title wider than the slide breaks between words",
    draw.wrap("One two three", 8),
    { "One two", "three" }
  )
  T.eq(
    "a long line breaks between words, under its bullet",
    draw.reflow(
      { "- one two three four", "#+begin_src lua", "a long line of code stays", "#+end_src" },
      12
    ),
    { "- one two", "  three four", "#+begin_src lua", "a long line of code stays", "#+end_src" }
  )
  local quoted, where = draw.reflow({
    "#+begin_quote",
    "one two three four",
    "- five six seven",
    "#+end_quote",
    "#+begin_example",
    "as written, however long",
    "#+end_example",
  }, 12)
  T.eq("a quote's lines break, in the room its bar leaves", quoted, {
    "#+begin_quote",
    "one two",
    "three four",
    "- five six",
    "  seven",
    "#+end_quote",
    "#+begin_example",
    "as written, however long",
    "#+end_example",
  })
  T.eq(
    "and the blocks are found where they moved to",
    vim.tbl_map(function(region)
      return { region.kind, region.from, region.to }
    end, where),
    { { "quote", 1, 6 }, { "example", 7, 9 } }
  )
  T.eq("the clock in minutes", bar.clock(65), "01:05")
  T.eq("and in hours", bar.clock(3725), "1:02:05")
  local function footer(o)
    local chunks = bar.footer(vim.tbl_extend("force", {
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
  T.eq("the footer starts with the clock", footer():sub(1, 7), " 01:05 ")
  T.eq("and ends counting the slides", footer():sub(-7), " 2 / 4 ")
  T.eq("the footer fits between the corners", vim.fn.strdisplaywidth(footer()), 58)
  T.eq(
    "with steps, notes and more below, still",
    vim.fn.strdisplaywidth(footer({ step = 2, steps = 3, notes = true, more = "↓" })),
    58
  )
  T.eq(
    "the steps as dots, notes and more below marked",
    footer({ step = 2, steps = 3, notes = true, more = "↓" }):match("↓ .*✎ .*● ● ○")
      ~= nil,
    true
  )
  T.eq(
    "pictures still being made are counted, then the count goes",
    { footer({ pending = 12 }):match("◌ 12 "), footer({ pending = 0 }):match("◌") },
    { "◌ 12 ", nil }
  )
  T.eq(
    "the count leaves the footer as wide as before",
    vim.fn.strdisplaywidth(footer({ pending = 12 })),
    58
  )
  T.eq("the bar is full on the last slide", footer({ index = 4 }):match("─"), nil)
end)

T.case("code output on a slide", function()
  local draw = require("org-present.pure.draw")
  local rows = draw.output({ { { "hello", "Ok" } }, { { "", "Ok" } } }, 12)
  T.eq("output sits in the panel under a row of air, trailing blanks dropped", rows, {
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
    "output wider than the panel ends in an ellipsis",
    draw.output({ { { "abcdefghijklmno", "Ok" } } }, 12)[2][2][1],
    "abcdefghi…"
  )
  T.eq("nothing printed, no row of air", draw.output({}, 12), {})
  T.eq(
    "while it runs, a mark that turns and then the seconds",
    { bar.running(0, 0), bar.running(11, 3) },
    { "⠋ running", "⠙ running 3s" }
  )
end)

T.case("slide images", function()
  local draw = require("org-present.pure.draw")
  T.eq("what is centered gets half the room left over", draw.indent(10, 41), 15)
  T.eq("what is wider than the room starts at the edge", draw.indent(50, 40), 0)
  local image = draw.image
  T.eq("a file link to a picture, beside the deck", image("[[file:a.png]]", "/d"), "/d/a.png")
  T.eq("a bare link with a description", image("  [[./b/c.JPG][shot]]", "/d"), "/d/b/c.JPG")
  T.eq("an absolute path stays", image("[[file:/x/y.webp]]", "/d"), "/x/y.webp")
  T.eq(
    "a path from the home folder is expanded",
    image("[[file:~/shots/a.png]]", "/d"),
    vim.fs.normalize("~/shots/a.png")
  )
  T.eq(
    "a star or a percent sign in a name is a character, not a pattern",
    { image("[[file:a*b.png]]", "/d"), image("[[file:100%.png]]", "/d") },
    { "/d/a*b.png", "/d/100%.png" }
  )
  T.eq("a link to something else is text", image("[[file:notes.org]]", "/d"), nil)
  T.eq("a picture inside a sentence is text", image("see [[file:a.png]]", "/d"), nil)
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
  local images, panels, stops =
    require("org-present.screen.extmarks").apply(buf, ns, lines, 1, 40, "/deck")
  T.eq("each block is a stop for Tab, at its first line inside", stops, {
    { row = 5, last = 6 },
    { row = 8, last = 9 },
    { row = 10, last = 12 },
    { row = 13, last = 13 },
    { row = 16, last = 17 },
  })
  T.eq("each code panel is handed over with its rows and width", panels[1], {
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
  T.eq("a level-2 headline trades its stars for a diamond", rows[1], {
    text = "◆ ",
    hidden = true,
  })
  T.eq("a ticked box is a check mark in place of the bullet", rows[2].text, "✔")
  T.eq("a nested item gets a hollow bullet", rows[3].text, "◦")
  T.eq("a code block's first line is its language", vim.trim(rows[4].text), "lua")
  T.eq(
    "a row of panel separates the language from the code",
    vim.fn.strdisplaywidth(rows[4].below),
    panels[1].w + 1
  )
  T.eq("and its fences are hidden", rows[4].hidden and rows[6].hidden, true)
  T.eq("code sits on a panel with a shadow on its right", {
    rows[5].hl,
    rows[5].text:sub(-3),
  }, { "OrgPresentCode", "▌" })
  T.eq("and a shadow below it", vim.trim(rows[6].below):sub(-3), "▘")
  T.eq("a quote gets a bar", rows[8].text, "▌ ")
  T.eq("its fences too, hidden", { rows[7].text, rows[7].hidden }, { "▌ ", true })
  T.eq("a table's rows are drawn as a grid over the hidden text", {
    rows[10].text,
    rows[10].hidden,
  }, { "│ a │", true })
  T.eq("a border opens the table above its first row", rows[10].below, "┌───┐")
  T.eq("its rule joins the columns", rows[11].text, "├───┤")
  T.eq("and the last row closes it", { rows[12].text, rows[12].below }, {
    "│ b │",
    "└───┘",
  })
  T.eq("a picture's line is hidden and handed over", {
    rows[13].hidden,
    images,
  }, { true, { { row = 13, path = "/deck/pic.png", width = 16 } } })
  T.eq("emphasis hides its markers and keeps its color", rows[14], {
    text = "",
    hidden = true,
    hl = "@org.bold",
  })
  T.eq("a code line wider than the panel ends in an ellipsis", {
    rows[16].hidden,
    rows[16].text:find("…▌", 1, true) ~= nil,
  }, { true, true })
end)

T.case("a custom block draws among the marks of the slide, in its place", function()
  local lines = { "a *b* c", "#+begin_src mermaid", "graph", "#+end_src", "d *e* f" }
  local buf = vim.api.nvim_create_buf(false, true)
  vim.api.nvim_buf_set_lines(buf, 0, -1, false, lines)
  local ns = vim.api.nvim_create_namespace("test_custom_order")
  local function rows()
    return vim.tbl_map(function(mark)
      return mark[2]
    end, vim.api.nvim_buf_get_extmarks(buf, ns, 0, -1, {}))
  end
  local before
  local _, panels, stops =
    require("org-present.screen.extmarks").apply(buf, ns, lines, 1, 40, "/", {
      mermaid = function()
        before = rows()
        return true
      end,
    })
  T.eq("what comes before it is marked already when it draws", {
    #before > 0,
    vim.tbl_filter(function(row)
      return row ~= 0
    end, before),
  }, { true, {} })
  local after = rows()
  T.eq("what comes after is marked too", vim.tbl_contains(after, 4), true)
  T.eq("and the block it drew itself is left as it drew it", {
    vim.tbl_contains(after, 1),
    vim.tbl_contains(after, 2),
    vim.tbl_contains(after, 3),
  }, { false, false, false })
  T.eq("it is no panel, and Tab stops at all of it", { panels, stops }, {
    {},
    { { row = 2, last = 4 } },
  })
end)

T.case("present custom blocks", function()
  local lines = { "#+begin_src mermaid", "graph", "#+end_src", "#+begin_src lua", "x", "#+end_src" }
  local buf = vim.api.nvim_create_buf(false, true)
  vim.api.nvim_buf_set_lines(buf, 0, -1, false, lines)
  local seen
  local _, panels = require("org-present.screen.extmarks").apply(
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
  T.eq("a block handler gets its block and draws it instead", seen, { 1, 3, "src", "mermaid" })
  T.eq("only the other block is a panel, wide enough for its output", panels, {
    { from = 4, to = 6, w = 30, lang = "lua" },
  })
end)

T.case("a table as a grid", function()
  local draw = require("org-present.pure.draw")
  local function text(chunks)
    return table.concat(vim.tbl_map(function(chunk)
      return chunk[1]
    end, chunks))
  end
  local function drawn(lines, width)
    local grid = gridmod.grid(lines, width or 80)
    local out = { text(grid.top) }
    for i, row in ipairs(grid.rows) do
      out[#out + 1] = text(row)
      for _, more in ipairs(grid.extra[i] or {}) do
        out[#out + 1] = text(more)
      end
    end
    out[#out + 1] = text(grid.bottom)
    return out
  end

  T.eq(
    "table: columns take their widest cell, a rule joins header and body",
    drawn({
      "| Key | Does |",
      "|-----+------|",
      "| n | next step |",
    }),
    {
      "┌─────┬───────────┐",
      "│ Key │ Does      │",
      "├─────┼───────────┤",
      "│ n   │ next step │",
      "└─────┴───────────┘",
    }
  )
  T.eq(
    "table: a column of numbers is right-aligned, as Org does",
    drawn({
      "| Region | Requests |",
      "|--------+----------|",
      "| north | 12 000 |",
      "| south | 9400 |",
    })[4],
    "│ north  │   12 000 │"
  )
  T.eq(
    "table: a row with fewer cells is padded, one without a last pipe is read",
    drawn({
      "| a | b",
      "| c",
    }),
    {
      "┌───┬───┐",
      "│ a │ b │",
      "│ c │   │",
      "└───┴───┘",
    }
  )
  T.eq("table: an indented table keeps its indent", drawn({ "  | a |" }), {
    "  ┌───┐",
    "  │ a │",
    "  └───┘",
  })
  T.eq(
    "table: a cell too wide for the room goes on to more lines, at its spaces",
    drawn({
      "| a | a very long cell indeed |",
    }, 20),
    {
      "┌───┬──────────────┐",
      "│ a │ a very long  │",
      "│   │ cell indeed  │",
      "└───┴──────────────┘",
    }
  )
  T.eq(
    "table: every cell of a row that breaks is as tall as the row",
    drawn({
      "| one | two three four |",
      "| x | y |",
    }, 16),
    {
      "┌─────┬────────┐",
      "│ one │ two    │",
      "│     │ three  │",
      "│     │ four   │",
      "│ x   │ y      │",
      "└─────┴────────┘",
    }
  )
  T.eq(
    "table: a word keeps its column while others can give up room",
    drawn({ "| extraordinary | a b c d e f g h |" }, 28),
    {
      "┌───────────────┬──────────┐",
      "│ extraordinary │ a b c d  │",
      "│               │ e f g h  │",
      "└───────────────┴──────────┘",
    }
  )
  T.eq("table: a word longer than any room is cut in the end", drawn({ "| abcdefghij |" }, 7), {
    "┌─────┐",
    "│ abc │",
    "│ def │",
    "│ ghi │",
    "│ j   │",
    "└─────┘",
  })

  local grid = gridmod.grid({ "| *Name* | b |", "|---+---|", "| /x/ | y |" }, 80)
  T.eq("table: the header takes its color and the borders theirs", {
    grid.rows[1][1],
    grid.rows[1][3],
    grid.rows[3][3],
  }, {
    { "│", "OrgPresentTableRule" },
    { "Name", { "OrgPresentTableHead", "@org.bold" } },
    { "x", "@org.italic" },
  })
  T.eq("table: emphasis markers take no room", text(grid.rows[1]):find("*", 1, true), nil)
  T.eq(
    "table: an alignment row sets each column's side and takes no room",
    drawn({
      "| Name | Qty | Note |",
      "| <l> | <c> | <r> |",
      "|---+---+---|",
      "| apple | 3 | ok |",
    }),
    {
      "┌───────┬─────┬──────┐",
      "│ Name  │ Qty │ Note │",
      "",
      "├───────┼─────┼──────┤",
      "│ apple │  3  │   ok │",
      "└───────┴─────┴──────┘",
    }
  )
  T.eq("table: and is handed over as hidden", gridmod.grid({ "| a |", "| <r> |" }, 80).hidden, {
    [2] = true,
  })
  T.eq("table: a side overrules a column of numbers", drawn({ "| 1 |", "| <l> |", "| 22 |" }), {
    "┌────┐",
    "│ 1  │",
    "",
    "│ 22 │",
    "└────┘",
  })
  T.eq(
    "table: a width cuts the column, with or without a side",
    drawn({
      "| alexander | a long text |",
      "| <5> | <r6> |",
    }),
    {
      "┌───────┬────────┐",
      "│ alex… │ a lon… │",
      "",
      "└───────┴────────┘",
    }
  )
  local lines = gridmod.grid({ "| *two words* here |" }, 12)
  T.eq("table: emphasis goes on over the break", {
    lines.rows[1][3],
    lines.extra[1][1][3],
  }, { { "two", "@org.bold" }, { "words", "@org.bold" } })
  T.eq(
    "table: a row with a cookie among other text is a row of data",
    drawn({
      "| a | <5> |",
    }),
    {
      "┌───┬─────┐",
      "│ a │ <5> │",
      "└───┴─────┘",
    }
  )
end)

T.case("a table's alignment row is concealed", function()
  local lines = { "| a |", "| <r> |", "|---|", "| b |" }
  local buf = vim.api.nvim_create_buf(false, true)
  vim.api.nvim_buf_set_lines(buf, 0, -1, false, lines)
  local ns = vim.api.nvim_create_namespace("test_org_present_cookies")
  require("org-present.screen.extmarks").apply(buf, ns, lines, 1, 40, "/deck")
  local marks = {}
  for _, m in ipairs(vim.api.nvim_buf_get_extmarks(buf, ns, 0, -1, { details = true })) do
    marks[m[2] + 1] = vim.list_extend(marks[m[2] + 1] or {}, { m[4] })
  end
  local function has(row, field)
    for _, details in ipairs(marks[row] or {}) do
      if details[field] ~= nil then
        return details[field]
      end
    end
  end
  T.eq("table: the whole line goes, leaving no empty row", has(2, "conceal_lines"), "")
  T.eq("table: it draws nothing in its place", has(2, "virt_text"), nil)
  T.eq("table: the border above sits on the first row shown", has(1, "virt_lines_above"), true)
  T.eq("table: the next rows are drawn as usual", has(4, "virt_text") ~= nil, true)
end)

T.case("every mark of a slide's dress wins over treesitter's highlights", function()
  local lines = { "*bold* and [[url][a link]] and \\alpha", "- [X] done", "| a | b |", "|---+---|" }
  local buf = vim.api.nvim_create_buf(false, true)
  vim.api.nvim_buf_set_lines(buf, 0, -1, false, lines)
  local ns = vim.api.nvim_create_namespace("test_org_present_priority")
  require("org-present.screen.extmarks").apply(buf, ns, lines, 1, 40, "/deck")
  local low, seen = {}, 0
  for _, m in ipairs(vim.api.nvim_buf_get_extmarks(buf, ns, 0, -1, { details = true })) do
    local priority = m[4].priority
    if priority then
      seen = seen + 1
      if priority <= vim.hl.priorities.treesitter then
        low[#low + 1] = m[4].hl_group or "virt_text"
      end
    end
  end
  T.eq("there are marks with a priority to look at", seen > 0, true)
  T.eq("none is at or below treesitter's priority", low, {})
end)

-- The marks `decorate` made, by row: { col, end_col, hl, conceal, text }.
local function marks_of(lines, width)
  local buf = vim.api.nvim_create_buf(false, true)
  vim.api.nvim_buf_set_lines(buf, 0, -1, false, lines)
  local ns = vim.api.nvim_create_namespace("test_org_present_marks")
  require("org-present.screen.extmarks").apply(buf, ns, lines, 1, width or 40, "/deck")
  local rows = {}
  for _, m in ipairs(vim.api.nvim_buf_get_extmarks(buf, ns, 0, -1, { details = true })) do
    local d = m[4]
    local text
    if d.virt_text then
      text = table.concat(vim.tbl_map(function(chunk)
        return chunk[1]
      end, d.virt_text))
    end
    rows[m[2] + 1] = rows[m[2] + 1] or {}
    table.insert(rows[m[2] + 1], {
      col = m[3],
      end_col = d.end_col,
      hl = d.hl_group,
      conceal = d.conceal,
      text = text,
      badge = d.virt_text and d.virt_text[1][2],
    })
  end
  return rows
end

local function mark_with(row, hl)
  for _, m in ipairs(row or {}) do
    if m.hl == hl or m.badge == hl then
      return m
    end
  end
end

T.case("headline keywords, priority and tags", function()
  local rows = marks_of({
    "** TODO [#A] Write it :work:urgent:",
    "** DONE Shipped",
    "** CANCELLED Dropped",
    "** Plain heading",
    "** TODOLIST is not a keyword",
    "** DONE Tagged :work:",
  })
  local todo = mark_with(rows[1], "OrgPresentTodo")
  T.eq("a TODO keyword is a badge in its own color", todo and todo.text, " TODO ")
  T.eq("in place of the word, which is hidden", {
    todo and todo.col,
    vim.iter(rows[1]):any(function(m)
      return m.conceal == "" and m.col == 3 and m.end_col == 7
    end),
  }, { 3, true })
  local priority = mark_with(rows[1], "OrgPresentPriority")
  T.eq("so does a priority", priority and { priority.col, priority.end_col }, { 8, 12 })
  local tags = mark_with(rows[1], "OrgPresentTag")
  T.eq("and the tags, fading", tags and { tags.col, tags.end_col }, { 22, 35 })
  T.eq("DONE is the color of done", mark_with(rows[2], "OrgPresentTaskDone").text, " DONE ")
  T.eq("CANCELLED has one of its own", mark_with(rows[3], "OrgPresentTaskOff").text, " CANCELLED ")
  local struck = mark_with(rows[2], "OrgPresentTaskText")
  T.eq(
    "what a finished task says is struck out",
    struck and { struck.col, struck.end_col },
    { 7, 15 }
  )
  T.eq("what an open one says is not", mark_with(rows[1], "OrgPresentTaskText"), nil)
  T.eq(
    "a struck headline leaves its tags out of it",
    mark_with(rows[6], "OrgPresentTaskText").end_col,
    14
  )
  T.eq("a plain heading has none of it", {
    mark_with(rows[4], "OrgPresentTodo"),
    mark_with(rows[4], "OrgPresentTag"),
  }, {})
  T.eq("nor a word that only starts like a keyword", mark_with(rows[5], "OrgPresentTodo"), nil)
end)

T.case("a table's text is hidden and its grid drawn after it", function()
  local rows = marks_of({ "| a | b |", "|---+---|", "| c | d |" })
  local function grid_col(row)
    return vim.iter(row):find(function(m)
      return m.text ~= nil
    end).col
  end
  T.eq("so that the cursor on column 0 is at the row's start, not past the grid", {
    grid_col(rows[1]),
    grid_col(rows[3]),
  }, { 9, 9 })
end)

T.case("description lists", function()
  local rows =
    marks_of({ "- term :: what it means", "  - inner one :: nested", "- plain item", "- a::b" })
  local term = mark_with(rows[1], "OrgPresentTerm")
  T.eq(
    "the term of a description item has its own color",
    term and { term.col, term.end_col },
    { 2, 6 }
  )
  local sep = vim.tbl_filter(function(m)
    return m.conceal
  end, rows[1])[1]
  T.eq("the :: becomes a dash", sep and { sep.col, sep.end_col, sep.conceal }, { 7, 9, "–" })
  T.eq("a nested one too", mark_with(rows[2], "OrgPresentTerm") ~= nil, true)
  T.eq("a plain item has no term", mark_with(rows[3], "OrgPresentTerm"), nil)
  T.eq("nor does a:: with no space around it", mark_with(rows[4], "OrgPresentTerm"), nil)
end)

T.case("horizontal rules", function()
  local rows = marks_of({ "above", "-----", "--------", "----", "- - -" }, 20)
  local rule = vim.tbl_filter(function(m)
    return m.text
  end, rows[2])[1]
  T.eq("five dashes are a line across the slide", rule and vim.fn.strdisplaywidth(rule.text), 18)
  T.eq("and hidden", vim.tbl_filter(function(m)
    return m.conceal ~= nil
  end, rows[2])[1] ~= nil, true)
  T.eq("more dashes are the same line", rows[3] ~= nil, true)
  T.eq("four are not a rule", rows[4], nil)
  T.eq("a list of dashes is not one", mark_with(rows[5], "OrgPresentRule"), nil)
end)

T.case("links on a slide", function()
  local draw = require("org-present.pure.draw")
  T.eq(
    "a link is a word: it is not broken at the spaces of its description",
    draw.wrap("go to [[https://orgmode.org/manual][the Org manual]] now", 18),
    { "go to", "[[https://orgmode.org/manual][the Org manual]] now" }
  )
  T.eq(
    "only what shows counts toward the width, not the address",
    draw.wrap("see [[https://a-very-long-address.example.org/with/a/path][docs]] here", 13),
    { "see [[https://a-very-long-address.example.org/with/a/path][docs]] here" }
  )

  local rows =
    marks_of({ "see [[https://a.org/x_y_z][the *docs* page]] ok", "[[https://b.org]]" }, 60)
  local link = mark_with(rows[1], "OrgPresentLink")
  T.eq("the description has the link's color", link and { link.col, link.end_col }, { 27, 42 })
  local hidden = vim.tbl_filter(function(m)
    return m.conceal ~= nil
  end, rows[1])
  table.sort(hidden, function(a, b)
    return a.col < b.col
  end)
  T.eq(
    "its target and brackets are hidden, and the emphasis inside still works",
    vim.tbl_map(function(m)
      return { m.col, m.end_col }
    end, hidden),
    { { 4, 27 }, { 31, 32 }, { 36, 37 }, { 42, 44 } }
  )
  T.eq("the underscores of an address are not emphasis", mark_with(rows[1], "@org.underline"), nil)
  local bare = mark_with(rows[2], "OrgPresentLink")
  T.eq(
    "a link with no description shows its address",
    bare and { bare.col, bare.end_col },
    { 2, 15 }
  )

  local grid = gridmod.grid({ "| [[https://a.org][docs]] | b |" }, 80)
  T.eq("a table cell shows a link's text", grid.rows[1][3][1], "docs")
end)

T.case("centered blocks", function()
  local draw = require("org-present.pure.draw")
  local rows = draw.reflow({
    "#+begin_center",
    "a sentence that is far too long to stay on one line of this slide",
    "#+end_center",
    "#+begin_example",
    "an example keeps its long line as it is, however long it may be here",
    "#+end_example",
  }, 30)
  local example
  for i, row in ipairs(rows) do
    if row == "#+begin_example" then
      example = rows[i + 1]
    end
  end
  T.eq(
    "a centered block breaks its lines between words, an example does not",
    { #rows > 6, example },
    { true, "an example keeps its long line as it is, however long it may be here" }
  )

  local lines =
    { "before", "#+begin_center", "hello", "*Bold* [[u][link]]", "#+end_center", "after" }
  local buf = vim.api.nvim_create_buf(false, true)
  vim.api.nvim_buf_set_lines(buf, 0, -1, false, lines)
  local ns = vim.api.nvim_create_namespace("test_org_present_center")
  require("org-present.screen.extmarks").apply(buf, ns, lines, 1, 40, "/deck")
  local function detail(row, field)
    local range = vim.api.nvim_buf_get_extmarks(buf, ns, { row - 1, 0 }, { row - 1, -1 }, {
      details = true,
    })
    for _, m in ipairs(range) do
      if m[4][field] ~= nil then
        return m[4][field]
      end
    end
  end
  T.eq("the opening fence's whole line is concealed", detail(2, "conceal_lines"), "")
  T.eq("and the closing one", detail(5, "conceal_lines"), "")
  T.eq(
    "a line is moved to the middle of the slide",
    detail(3, "virt_text")[1][1],
    string.rep(" ", 16)
  )
  T.eq(
    "its width is what shows, with no markers or link address",
    detail(4, "virt_text")[1][1],
    string.rep(" ", 14)
  )
  T.eq("text outside the block is not moved", detail(1, "virt_text"), nil)
end)

T.case("symbols on a slide", function()
  local draw = require("org-present.pure.draw")
  local rows = marks_of(
    { "H_{2}O and \\alpha, ~\\alpha~ and snake_case", "see [[https://a.org/\\to][x]]" },
    60
  )
  local shown = vim.tbl_filter(function(m)
    return m.text
  end, rows[1])
  T.eq(
    "a script and an entity are drawn in place of what is written",
    vim.tbl_map(function(m)
      return { m.col, m.text }
    end, shown),
    { { 1, "₂" }, { 11, "α" } }
  )
  local hidden = vim.tbl_filter(function(m)
    return m.conceal ~= nil
  end, rows[1])
  T.eq(
    "what is written is hidden; code only loses its ~ markers, its text is left",
    vim.tbl_map(function(m)
      return { m.col, m.end_col }
    end, hidden),
    { { 1, 5 }, { 11, 17 }, { 19, 20 }, { 26, 27 } }
  )
  T.eq(
    "nor is an address",
    vim.tbl_filter(function(m)
      return m.text
    end, rows[2])[1],
    nil
  )
  T.eq(
    "a symbol is one column when a line breaks",
    draw.wrap("\\alpha \\beta \\gamma \\delta", 6),
    { "\\alpha \\beta \\gamma", "\\delta" }
  )
  local grid = gridmod.grid({ "| \\alpha | x_{2} |" }, 80)
  T.eq(
    "a table cell shows the symbols",
    { grid.rows[1][3][1], grid.rows[1][8][1] },
    { "α", "x₂" }
  )
end)

T.case("lit lines of a code panel", function()
  local rows = marks_of({
    "#+begin_src lua :hl 2-3",
    "one",
    "two",
    "three",
    "four",
    "#+end_src",
    "#+begin_src lua",
    "plain",
    "#+end_src",
  }, 40)
  local function dim(row)
    return mark_with(rows[row], "OrgPresentDim") ~= nil
  end
  T.eq(
    "the lines that are not named are dimmed",
    { dim(2), dim(3), dim(4), dim(5) },
    { true, false, false, true }
  )
  T.eq("a block with no :hl is not", dim(8), false)
end)

T.case("footer with a duration", function()
  local draw = require("org-present.pure.draw")
  local function chunks(o)
    local opts = vim.tbl_extend("force", {
      index = 2,
      total = 4,
      step = 1,
      steps = 1,
      elapsed = 300,
      duration = 1800,
      width = 70,
    }, o or {})
    if opts.duration == false then
      opts.duration = nil
    end
    return bar.footer(opts)
  end
  local function text(c)
    return table.concat(vim.tbl_map(function(chunk)
      return chunk[1]
    end, c))
  end
  T.eq(
    "the clock says how long the talk is meant to take",
    text(chunks()):sub(1, 15),
    " 05:00 / 30:00 "
  )
  T.eq("on time, it is the plain clock's color", chunks()[1][2], "OrgPresentTime")
  T.eq(
    "a quarter of the time gone, a quarter of the way: on time",
    chunks({ index = 2, elapsed = 450 })[1][2],
    "OrgPresentTime"
  )
  T.eq("far more time gone than talk: late", chunks({ elapsed = 1200 })[1][2], "OrgPresentMore")
  T.eq(
    "past the time is late whatever the slide",
    chunks({ index = 4, elapsed = 1900 })[1][2],
    "OrgPresentMore"
  )
  T.eq(
    "ahead of the time is not late",
    chunks({ index = 4, elapsed = 100 })[1][2],
    "OrgPresentTime"
  )
  T.eq("it fits between the corners", vim.fn.strdisplaywidth(text(chunks())), 68)
  T.eq(
    "with no duration it is the clock alone, as before",
    text(chunks({ duration = false })):sub(1, 7),
    " 05:00 "
  )
end)

T.case("what a command printed, as rows", function()
  local result = require("org-present.pure.draw").result
  T.eq(
    "output lines, errors in their color",
    result({ code = 3, stdout = "out\n", stderr = "err\n" }),
    {
      { "out", "OrgPresentOutput" },
      { "err", "OrgPresentError" },
    }
  )
  T.eq("terminal colors are dropped", result({ code = 0, stdout = "\27[31mred\27[0m" }), {
    { "red", "OrgPresentOutput" },
  })
  T.eq("success with nothing printed", result({ code = 0 }), { { "✓", "OrgPresentOutput" } })
  T.eq("failure with nothing printed", result({ code = 2 }), { { "exit 2", "OrgPresentError" } })
end)
