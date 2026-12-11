local T = require("helpers")

local function press(keys)
  vim.api.nvim_feedkeys(vim.keycode(keys), "x", false)
end

local function footer()
  local chunks = vim.api.nvim_win_get_config(0).footer or {}
  return table.concat(vim.tbl_map(function(chunk)
    return chunk[1]
  end, chunks))
end

local function count()
  return footer():match("%d+ / %d+")
end

local function titled(title)
  return #vim.tbl_filter(function(win)
    return vim.inspect(vim.api.nvim_win_get_config(win).title or ""):find(title, 1, true) ~= nil
  end, vim.api.nvim_list_wins())
end

local function output()
  local ns = vim.api.nvim_create_namespace("org_present")
  return vim.inspect(vim.tbl_map(function(mark)
    return mark[4].virt_lines
  end, vim.api.nvim_buf_get_extmarks(0, ns, 0, -1, { details = true })))
end

T.case("a presentation, from start to end", function()
  local dir = vim.fn.tempname()
  vim.fn.mkdir(dir, "p")
  vim.fn.writefile({
    "#+TITLE: Deck",
    "",
    "* First",
    ":NOTES:",
    "hello",
    ":END:",
    "one",
    "#+PAUSE",
    "two",
    "#+begin_src lua",
    "print(6 * 7)",
    "#+end_src",
    "",
    "* Second",
    "end",
  }, dir .. "/deck.org")
  vim.cmd.edit(dir .. "/deck.org")
  vim.bo.filetype = "org"
  local laststatus = vim.o.laststatus
  local seen = {}
  vim.api.nvim_create_autocmd("User", {
    pattern = "OrgPresent*",
    callback = function(ev)
      seen[#seen + 1] = ev.match .. ev.data.index
    end,
  })
  vim.api.nvim_win_set_cursor(0, { 3, 0 })
  require("org-present").start()
  T.eq("it starts at the slide under the cursor, counting the cover", count(), "2 / 3")
  T.eq("it hides the statusline", vim.o.laststatus, 0)
  T.eq("the first step of a paced slide", footer():match("●○") ~= nil, true)
  T.eq("the notes are marked", footer():find("✎", 1, true) ~= nil, true)
  press("n")
  T.eq(
    "n shows the next step first",
    { count(), footer():match("●●") ~= nil },
    { "2 / 3", true }
  )
  press("<Tab>")
  T.eq("Tab goes to the next block, its first line inside", vim.fn.getline("."), "print(6 * 7)")
  press("<S-Tab>")
  T.eq("Shift-Tab with no block before wraps to the last one", vim.fn.getline("."), "print(6 * 7)")
  press("r")
  T.eq(
    "r runs the block, its output in the panel",
    output():find('"42", "OrgPresentOutput"', 1, true) ~= nil,
    true
  )
  press("R")
  T.eq("R clears it", output():find("42", 1, true), nil)
  press("N")
  T.eq("N shows the notes", titled("Notes"), 1)
  press("N")
  T.eq("and hides them", titled("Notes"), 0)
  press("n")
  T.eq("then n goes to the next slide", count(), "3 / 3")
  press("p")
  T.eq(
    "p goes back with every step shown",
    { count(), footer():match("●●") ~= nil },
    { "2 / 3", true }
  )
  press("1G")
  T.eq("a count before G jumps", count(), "1 / 3")
  press("?")
  T.eq("? lists the keys", titled("Keys"), 1)
  press("q")
  T.eq("q closes the list only", { titled("Keys"), vim.o.laststatus }, { 0, 0 })
  press("q")
  T.eq("q ends it and brings the statusline back", vim.o.laststatus, laststatus)
  T.eq("events tell where it went", seen, {
    "OrgPresentEnter2",
    "OrgPresentSlide2",
    "OrgPresentSlide3",
    "OrgPresentSlide2",
    "OrgPresentSlide1",
    "OrgPresentLeave1",
  })
  T.eq("current() is nil once it ended", require("org-present").current(), nil)
  vim.cmd("OrgPresent")
  T.eq(":OrgPresent starts it", count(), "2 / 3")
  T.eq("current() tells the slide", require("org-present").current().title, "First")
  press("q")
end)

T.case("no slides", function()
  local messages = {}
  T.stub(vim, "notify", function(msg)
    messages[#messages + 1] = msg
  end)
  vim.cmd.enew()
  vim.api.nvim_buf_set_lines(0, 0, -1, false, { "just text" })
  require("org-present").start()
  T.eq("a file with no headline says why", messages, { "No slides: a slide is a level-1 headline" })
end)

T.case("Tab between blocks", function()
  vim.cmd.enew()
  vim.bo.filetype = "org"
  vim.api.nvim_buf_set_lines(0, 0, -1, false, {
    "* Blocks",
    "text",
    "#+begin_src lua",
    "local a = 1",
    "#+end_src",
    "#+begin_quote",
    "said",
    "#+end_quote",
    "| x | y |",
  })
  require("org-present").start()
  local seen = {}
  for _, key in ipairs({ "<Tab>", "<Tab>", "<Tab>", "<Tab>", "<S-Tab>", "<S-Tab>" }) do
    press(key)
    seen[#seen + 1] = vim.trim(vim.fn.getline("."))
  end
  T.eq("Tab walks the blocks in order and wraps, Shift-Tab walks back", seen, {
    "local a = 1",
    "said",
    "| x | y |",
    "local a = 1",
    "| x | y |",
    "said",
  })
  press("q")
end)

T.case("pictures in the middle of the slide", function()
  local dir = vim.fn.tempname()
  vim.fn.mkdir(dir, "p")
  vim.fn.writefile({ "" }, dir .. "/pic.png")
  local placed
  T.stub(package.loaded, "snacks", {
    image = {
      supports = function()
        return true
      end,
      placement = {
        new = function(_, _, opts)
          placed = opts
        end,
        clean = function() end,
      },
      util = {
        fit = function()
          return { width = 10, height = 4 }
        end,
      },
    },
  })
  vim.cmd.enew()
  vim.bo.filetype = "org"
  vim.api.nvim_buf_set_lines(0, 0, -1, false, {
    "* Picture",
    "[[file:" .. dir .. "/pic.png]]",
    "* With text",
    "Before",
    "[[file:" .. dir .. "/pic.png]]",
    "* Missing",
    "[[file:" .. dir .. "/gone.png]]",
  })
  require("org-present").start()
  local buf = vim.api.nvim_get_current_buf()
  local width = vim.api.nvim_win_get_width(0) - 4
  local row = placed.pos[1]
  local col = math.floor((width - 10) / 2)
  placed.on_update_pre({ img = { file = dir .. "/pic.png" }, opts = placed })
  T.eq("a picture is laid out from the column that centers it", {
    placed.pos,
    placed.range,
    vim.api.nvim_buf_get_lines(buf, row - 1, row, false)[1],
  }, { { row, col }, { row, col, row, col + 1 }, string.rep(" ", col + 1) })
  local lift = vim.api.nvim_create_namespace("org_present_picture")
  local function lifted()
    local marks = vim.api.nvim_buf_get_extmarks(buf, lift, 0, -1, { details = true })
    return marks[1] and #marks[1][4].virt_lines or 0
  end
  local above = vim.api.nvim_win_text_height(0, { end_row = row - 2 }).all
  T.eq(
    "a picture alone on its slide sits in the middle of the room below the title",
    lifted(),
    math.floor((vim.api.nvim_win_get_height(0) - above - 4) / 2)
  )

  press("n")
  placed.on_update_pre({ img = { file = dir .. "/pic.png" }, opts = placed })
  T.eq("a picture with text around it stays where it is", lifted(), 0)

  press("n")
  local ns = vim.api.nvim_create_namespace("org_present")
  local label
  for _, mark in ipairs(vim.api.nvim_buf_get_extmarks(0, ns, 0, -1, { details = true })) do
    local chunks = mark[4].virt_text or {}
    if chunks[2] and chunks[2][1]:find("gone.png", 1, true) then
      label = chunks
    end
  end
  T.eq(
    "a picture that cannot be shown leaves its label in the middle",
    #label[1][1],
    math.floor((width - vim.fn.strdisplaywidth(label[2][1])) / 2)
  )
  press("q")
end)

T.case("large titles and headings", function()
  local placed, pending = {}, {}
  T.stub(package.loaded, "snacks", {
    image = {
      supports = function()
        return true
      end,
      placement = {
        new = function(_, file, opts)
          placed[#placed + 1] = { file = file, row = opts.pos[1], rows = opts.max_height }
        end,
        clean = function() end,
      },
      util = {
        fit = function()
          return { width = 10, height = 3 }
        end,
      },
    },
  })
  local lettering = require("org-present.lettering")
  T.stub(lettering, "ready", function()
    return true
  end)
  T.stub(lettering, "cell", function()
    return { width = 16, height = 36, scale = 2 }
  end)
  T.stub(lettering, "font", function()
    return "/fonts/Mono.ttf"
  end)
  local made = {}
  T.stub(lettering, "get", function(spec, done)
    if made[spec.text] then
      return "/big/" .. spec.text
    end
    pending[#pending + 1] = function()
      made[spec.text] = true
      if done then
        done("/big/" .. spec.text)
      end
    end
  end)
  require("org-present").setup({})
  vim.cmd.enew()
  vim.bo.filetype = "org"
  vim.api.nvim_buf_set_lines(0, 0, -1, false, {
    "* Why",
    "** The fix",
    "text",
    "#+begin_src bash",
    "** not a heading",
    "#+end_src",
  })
  require("org-present").start()
  local ns = vim.api.nvim_create_namespace("org_present")
  local function band()
    for _, mark in ipairs(vim.api.nvim_buf_get_extmarks(0, ns, 0, -1, { details = true })) do
      for _, chunk in ipairs(mark[4].virt_text or {}) do
        if chunk[2] == "OrgPresentTitle" then
          return true
        end
      end
    end
    return false
  end
  T.eq("a title not made yet shows as text", { band(), #placed }, { true, 0 })
  while #pending > 0 do
    table.remove(pending, 1)()
  end
  vim.wait(1000, function()
    return #placed > 0
  end)
  T.eq("pictures made together redraw the slide once", #placed, 2)
  T.eq(
    "and a cursor that had not moved is back where the slide starts",
    { vim.trim(vim.fn.getline(".")), vim.fn.winsaveview().topline },
    { "** The fix", 1 }
  )
  local seen = {}
  for _, p in ipairs(placed) do
    seen[p.file] = p.rows
  end
  T.eq("once made, the slide shows the title and its heading large", seen, {
    ["/big/Why"] = 3,
    ["/big/The fix"] = 2,
  })
  T.eq("and no band", band(), false)
  press("q")
  require("org-present").setup({})
end)

T.case("a large cover", function()
  local placed, pending, made = {}, {}, {}
  T.stub(package.loaded, "snacks", {
    image = {
      supports = function()
        return true
      end,
      placement = {
        new = function(_, file, opts)
          placed[file] = opts.max_height
        end,
        clean = function() end,
      },
      util = {
        fit = function()
          return { width = 10, height = 2 }
        end,
      },
    },
  })
  local lettering = require("org-present.lettering")
  T.stub(lettering, "ready", function()
    return true
  end)
  T.stub(lettering, "cell", function()
    return { width = 16, height = 36, scale = 2 }
  end)
  T.stub(lettering, "font", function()
    return "/fonts/Mono.ttf"
  end)
  T.stub(lettering, "get", function(spec, done)
    local key = spec.text .. "@" .. spec.rows
    if made[key] then
      return "/big/" .. key
    end
    pending[#pending + 1] = function()
      made[key] = true
      if done then
        done("/big/" .. key)
      end
    end
  end)
  require("org-present").setup({})
  vim.cmd.enew()
  vim.bo.filetype = "org"
  vim.api.nvim_buf_set_lines(0, 0, -1, false, {
    "#+TITLE: Deck",
    "#+AUTHOR: Me",
    "#+DATE: today",
    "* First",
    "one",
  })
  vim.api.nvim_win_set_cursor(0, { 1, 0 })
  require("org-present").start()
  while #pending > 0 do
    table.remove(pending, 1)()
  end
  vim.wait(1000, function()
    return next(placed) ~= nil
  end)
  T.eq("the cover's title is four rows tall, author and date two", placed, {
    ["/big/Deck@4"] = 4,
    ["/big/Me@2"] = 2,
    ["/big/today@2"] = 2,
  })
  local text = {}
  for _, mark in ipairs(vim.api.nvim_buf_get_extmarks(0, -1, 0, -1, { details = true })) do
    for _, chunk in ipairs(mark[4].virt_text or {}) do
      text[#text + 1] = chunk[1]
    end
  end
  T.eq(
    "and none of them is left as text",
    table.concat(text):find("Me", 1, true) == nil
      and table.concat(text):find("Deck", 1, true) == nil,
    true
  )
  press("q")
  require("org-present").setup({})
end)

T.case("titles as text, and back", function()
  local placed, notified = {}, {}
  T.stub(package.loaded, "snacks", {
    image = {
      supports = function()
        return true
      end,
      placement = {
        new = function(_, file)
          placed[#placed + 1] = file
        end,
        clean = function() end,
      },
      util = {
        fit = function()
          return { width = 10, height = 3 }
        end,
      },
    },
  })
  local lettering = require("org-present.lettering")
  local ready = true
  T.stub(lettering, "ready", function()
    return ready
  end)
  T.stub(lettering, "cell", function()
    return { width = 16, height = 36, scale = 2 }
  end)
  T.stub(lettering, "font", function()
    return "/fonts/Mono.ttf"
  end)
  T.stub(lettering, "get", function(spec)
    return "/big/" .. spec.text
  end)
  T.stub(vim, "notify", function(msg)
    notified[#notified + 1] = msg
  end)
  vim.cmd.enew()
  vim.bo.filetype = "org"
  vim.api.nvim_buf_set_lines(0, 0, -1, false, { "* Why", "text" })
  vim.cmd("OrgPresent text")
  T.eq(":OrgPresent text draws the title as text", #placed, 0)
  press("T")
  T.eq("T draws it large", placed, { "/big/Why" })
  placed = {}
  press("T")
  T.eq("and T again, as text", #placed, 0)
  ready = false
  press("T")
  T.eq("large titles that cannot show stay text, and say why", { #placed, #notified }, { 0, 1 })
  press("q")
  T.eq(
    "a mode that does not exist is refused",
    vim.api.nvim_cmd({ cmd = "OrgPresent", args = { "huge" } }, { output = true }) == ""
      and notified[2],
    'org-present: titles must be "large" or "text", not "huge"'
  )
end)

T.case("large titles follow the color scheme", function()
  local asked = {}
  T.stub(package.loaded, "snacks", {
    image = {
      supports = function()
        return true
      end,
      placement = { new = function() end, clean = function() end },
      util = {
        fit = function()
          return { width = 10, height = 3 }
        end,
      },
    },
  })
  local lettering = require("org-present.lettering")
  T.stub(lettering, "ready", function()
    return true
  end)
  T.stub(lettering, "cell", function()
    return { width = 16, height = 36, scale = 2 }
  end)
  T.stub(lettering, "font", function()
    return "/fonts/Mono.ttf"
  end)
  T.stub(lettering, "get", function(spec)
    asked[#asked + 1] = spec.text == "Why" and spec.fg or nil
    return "/big/" .. spec.text
  end)
  vim.cmd.enew()
  vim.bo.filetype = "org"
  vim.api.nvim_buf_set_lines(0, 0, -1, false, { "* Why", "text" })
  require("org-present").start()
  vim.api.nvim_set_hl(0, "OrgPresentTitle", { bg = 0x222222 })
  vim.api.nvim_exec_autocmds("ColorScheme", {})
  T.eq("a new color scheme draws the title again, in its colors", asked[#asked], 0x222222)
  press("q")
  vim.api.nvim_set_hl(0, "OrgPresentTitle", {})
  require("org-present.colors").apply({})
end)

local function math_deck(lines, opts, ready)
  local placed = {}
  T.stub(package.loaded, "snacks", {
    image = {
      supports = function()
        return true
      end,
      placement = {
        new = function(_, file, o)
          placed[#placed + 1] = { file = file, range = o.range, w = o.max_width, h = o.max_height }
        end,
        clean = function() end,
      },
      util = {
        fit = function()
          return { width = 10, height = 3 }
        end,
      },
    },
  })
  local latex = require("org-present.latex")
  T.stub(latex, "ready", function()
    return ready
  end)
  T.stub(require("org-present.lettering"), "cell", function()
    return { width = 16, height = 36, scale = 2 }
  end)
  T.stub(latex, "get", function(spec)
    if not spec.tex:find("broken", 1, true) then
      return "/math/" .. spec.tex
    end
  end)
  T.stub(latex, "size", function(path)
    return path:find("int", 1, true) and { width = 160, height = 108 }
      or { width = 96, height = 36 }
  end)
  require("org-present").setup(opts or {})
  vim.cmd.enew()
  vim.bo.filetype = "org"
  vim.api.nvim_buf_set_lines(0, 0, -1, false, lines)
  require("org-present").start({ titles = "text" })
  local text = vim.api.nvim_buf_get_lines(0, 0, -1, false)
  press("q")
  require("org-present").setup({})
  return placed, text
end

T.case("formulas as pictures", function()
  local placed, text = math_deck({
    "* Math",
    "Energy $E = mc^2$ here.",
    "\\[ \\int x \\]",
    "#+begin_src lua",
    "print('$a$')",
    "#+end_src",
  }, {}, true)
  T.eq(
    "a formula in a line and one on its own rows are pictures",
    vim.tbl_map(function(p)
      return p.file
    end, placed),
    { "/math/E = mc^2", "/math/\\int x" }
  )
  local row = vim.iter(text):find(function(line)
    return line:find("^Energy")
  end)
  T.eq(
    "the one in the line takes the picture's six cells, as a word would",
    vim.fn.strdisplaywidth(row),
    #"Energy " + 6 + #" here."
  )
  T.eq("and its picture is one row, over those cells", {
    placed[1].h,
    placed[1].range[4] - placed[1].range[2],
    placed[1].w,
  }, { 1, 4 * 6, 4 })
  T.eq("the display one is as many rows as it needs", placed[2].h, 3)
  T.eq("a formula in code stays code", vim.tbl_contains(text, "print('$a$')"), true)
end)

T.case("formulas as text", function()
  local lines = { "* Math", "Energy $E = mc^2$ here.", "\\[ \\int x \\]" }
  local placed, text = math_deck(lines, {}, false)
  T.eq("where pictures cannot be, none is made", #placed, 0)
  T.eq("a formula in a line is text", vim.tbl_contains(text, "Energy E = mc² here."), true)
  T.eq(
    "a display one is a math panel with its source",
    vim.list_contains(text, "#+begin_math") and vim.list_contains(text, "\\int x"),
    true
  )
  placed = math_deck(lines, { math = false }, true)
  T.eq("math = false keeps them text", #placed, 0)
  placed = math_deck(vim.list_extend({ "#+STARTUP: nolatexpreview" }, lines), {}, true)
  T.eq("and so does #+STARTUP: nolatexpreview", #placed, 0)
  placed = math_deck(vim.list_extend({ "#+STARTUP: latexpreview" }, lines), { math = false }, true)
  T.eq("#+STARTUP: latexpreview draws them over math = false", #placed, 2)
end)

T.case("a margin above and below the slides", function()
  local present = require("org-present")
  vim.cmd.enew()
  vim.bo.filetype = "org"
  vim.api.nvim_buf_set_lines(0, 0, -1, false, { "* Slide", ":NOTES:", "hello", ":END:" })
  local function floats()
    return vim.tbl_filter(function(win)
      return vim.api.nvim_win_get_config(win).relative ~= ""
        and vim.api.nvim_win_get_config(win).border ~= nil
    end, vim.api.nvim_list_wins())
  end
  local function slide(margin)
    present.setup({ margin = margin })
    present.start()
    local config = vim.api.nvim_win_get_config(0)
    local size = { config.row, config.height }
    press("N")
    local notes = vim.iter(floats()):find(function(win)
      return win ~= vim.api.nvim_get_current_win()
    end)
    size[3] = vim.api.nvim_win_get_config(notes).row
    press("q")
    vim.wait(50)
    return size
  end
  local lines = vim.o.lines
  T.eq("no margin: the slide takes the screen", slide(nil), { 0, lines - 2, lines - 10 })
  T.eq(
    "a margin leaves rows above and below, and lifts the notes",
    slide(2),
    { 2, lines - 6, lines - 12 }
  )
  present.setup({})
end)

T.case("the cursor is out of sight until it is moved", function()
  local present = require("org-present")
  vim.cmd.enew()
  vim.bo.filetype = "org"
  local deck = { "* One", "text", "more", "#+begin_src lua", "print(1)", "#+end_src", "* Two", "x" }
  vim.api.nvim_buf_set_lines(0, 0, -1, false, deck)
  vim.api.nvim_win_set_cursor(0, { 1, 0 })
  local before = vim.o.guicursor
  local function hidden()
    return vim.o.guicursor:find("OrgPresentHiddenCursor", 1, true) ~= nil
  end
  local function move(keys)
    press(keys)
    vim.api.nvim_exec_autocmds("CursorMoved", { buffer = 0 })
  end
  present.start()
  T.eq("a slide opens without a cursor", hidden(), true)
  move("j")
  T.eq("moving it brings it out", hidden(), false)
  press("n")
  T.eq("the next slide hides it again", hidden(), true)
  press("p")
  press("<Tab>")
  T.eq("Tab shows which block r will run", hidden(), false)
  press("gg")
  local typing
  local watch = vim.api.nvim_create_autocmd("CmdlineEnter", {
    callback = function()
      typing = hidden()
    end,
  })
  press(":<Esc>")
  vim.api.nvim_del_autocmd(watch)
  T.eq("it is there on the command line, and gone after", { typing, hidden() }, { false, true })
  press("?")
  T.eq("it is there in a popup", hidden(), false)
  press("q")
  T.eq("and gone back on the slide", hidden(), true)
  press("q")
  T.eq("ending gives the cursor back as it was", vim.o.guicursor, before)
  present.start()
  vim.opt.guicursor:append("a:OtherPluginCursor")
  press("q")
  T.eq(
    "what another plugin adds meanwhile stays, and only that",
    vim.o.guicursor,
    before .. ",a:OtherPluginCursor"
  )
  vim.o.guicursor = before
end)

T.case("a ready picture is drawn at once", function()
  local drawn = {}
  T.stub(package.loaded, "snacks", {
    image = {
      supports = function()
        return true
      end,
      image = { new = function() end },
      placement = {
        new = function(_, file)
          return { file = file }
        end,
        update = function(picture)
          drawn[#drawn + 1] = picture.file
        end,
        clean = function() end,
      },
      util = {
        fit = function()
          return { width = 10, height = 3 }
        end,
      },
    },
  })
  local lettering = require("org-present.lettering")
  T.stub(lettering, "ready", function()
    return true
  end)
  T.stub(lettering, "cell", function()
    return { width = 16, height = 36, scale = 2 }
  end)
  T.stub(lettering, "font", function()
    return "/fonts/Mono.ttf"
  end)
  T.stub(lettering, "get", function(spec)
    return "/big/" .. spec.text
  end)
  require("org-present").setup({})
  vim.cmd.enew()
  vim.bo.filetype = "org"
  vim.api.nvim_buf_set_lines(0, 0, -1, false, { "* Why", "one", "#+PAUSE", "two" })
  require("org-present").start()
  drawn = {}
  press("n")
  T.eq("a step draws the title before it returns", drawn, { "/big/Why" })
  press("q")
end)

T.case("a block shows that it is running", function()
  require("org-present").setup({})
  vim.cmd.enew()
  vim.bo.filetype = "org"
  local deck = { "* Wait", "#+begin_src sh", "sleep 0.6; echo done-at-last", "#+end_src" }
  vim.api.nvim_buf_set_lines(0, 0, -1, false, deck)
  vim.api.nvim_win_set_cursor(0, { 1, 0 })
  require("org-present").start()
  press("<Tab>")
  press("r")
  local first = output()
  T.eq("at once, a mark says it is running", first:find("running", 1, true) ~= nil, true)
  vim.wait(250)
  T.eq("and the mark turns", output() ~= first, true)
  vim.wait(3000, function()
    return output():find("done-at-last", 1, true) ~= nil
  end, 20)
  vim.wait(250)
  T.eq(
    "then the output takes its place for good",
    { output():find("done-at-last", 1, true) ~= nil, output():find("running", 1, true) },
    { true }
  )
  press("r")
  press("R")
  vim.wait(1000)
  T.eq(
    "a run cleared before it ends shows nothing when it does",
    { output():find("done-at-last", 1, true), output():find("running", 1, true) },
    {}
  )
  press("q")
end)

T.case("a diagram on a slide", function()
  local lines = {
    "#+LATEX_HEADER: \\usetikzlibrary{calc}",
    "* Flow",
    "\\begin{tikzpicture}",
    "  \\draw (0,0) -- (1,1);",
    "\\end{tikzpicture}",
  }
  local latex = require("org-present.latex")
  local asked
  T.stub(latex, "path", function(spec)
    asked = spec
    return "/diagram"
  end)
  local placed = math_deck(lines, {}, true)
  T.eq("it is a picture over its stand-in", #placed, 1)
  local _, text = math_deck(lines, {}, false)
  T.eq("without LaTeX or pictures it is a diagram panel with its source", {
    vim.list_contains(text, "#+begin_diagram"),
    vim.list_contains(text, "  \\draw (0,0) -- (1,1);"),
  }, { true, true })
  T.stub(latex, "failure", function()
    return "! Undefined control sequence."
  end)
  lines[4] = "  \\broken"
  local made, panel = math_deck(lines, {}, true)
  T.eq("one LaTeX cannot draw is its source, under what LaTeX said", {
    #made,
    vim.list_contains(panel, "! Undefined control sequence."),
    vim.list_contains(panel, "  \\broken"),
  }, { 0, true, true })
end)
