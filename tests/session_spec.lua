local T = require("helpers")
local press = T.press
local footer = T.footer
local count = T.count
local titled = T.titled
local output = T.output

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
  T.eq("the first step of a paced slide", footer():match("● ○") ~= nil, true)
  T.eq("the notes are marked", footer():find("✎", 1, true) ~= nil, true)
  press("n")
  T.eq(
    "n shows the next step first",
    { count(), footer():match("● ●") ~= nil },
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
    { count(), footer():match("● ●") ~= nil },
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
  vim.o.guicursor = ""
  present.start()
  T.eq("an empty 'guicursor' stays empty on a slide", vim.o.guicursor, "")
  press("q")
  T.eq("and after it", vim.o.guicursor, "")
  vim.o.guicursor = before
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

T.case("a block shows what it prints while it runs", function()
  require("org-present").setup({})
  T.deck({
    "* Build",
    "#+begin_src sh",
    "for i in 1 2 3 4 5 6 7 8 9 10 11 12; do echo line-$i.; done; sleep 1; echo the-end",
    "#+end_src",
  })
  require("org-present").start()
  press("<Tab>")
  press("r")
  local function says(text)
    return output():find(text, 1, true) ~= nil
  end
  vim.wait(900, function()
    return says("line-12.")
  end, 20)
  T.eq(
    "its last lines above the mark, before it ends",
    { says("line-3."), says("line-12."), says("running"), says("line-2."), says("the-end") },
    { true, true, true, false, false }
  )
  vim.wait(3000, function()
    return says("the-end")
  end, 20)
  T.eq("then all of it", { says("line-1."), says("running") }, { true, false })
  press("q")
end)

T.case("the timeout option ends a block", function()
  require("org-present").setup({ timeout = 0.2 })
  T.deck({ "* Wait", "#+begin_src sh", "exec sleep 5", "#+end_src" })
  require("org-present").start()
  press("<Tab>")
  press("r")
  vim.wait(3000, function()
    return output():find("timed out", 1, true) ~= nil
  end, 20)
  T.eq("a program is ended at the limit", output():find("timed out", 1, true) ~= nil, true)
  press("q")
  require("org-present").setup({})
end)

T.case("a thing taller than the window is scrolled into view", function()
  local present = require("org-present")
  present.setup({})
  vim.cmd.enew()
  vim.bo.filetype = "org"
  local deck = { "* Long", "#+begin_src lua", "x", "#+end_src", "#+PAUSE", "#+begin_src lua" }
  for i = 1, vim.o.lines + 10 do
    deck[#deck + 1] = "row " .. i
  end
  vim.list_extend(deck, { "#+end_src" })
  vim.api.nvim_buf_set_lines(0, 0, -1, false, deck)
  vim.api.nvim_win_set_cursor(0, { 1, 0 })
  present.start()
  local function bottom()
    return vim.api.nvim_win_call(0, function()
      return vim.fn.line("w$") == vim.api.nvim_buf_line_count(0)
    end)
  end
  T.eq("the first step is shown from its top", vim.fn.line("w0"), 1)
  press("n")
  T.eq("the next one shows its last row", bottom(), true)
  vim.api.nvim_exec_autocmds("CursorMoved", { buffer = 0 })
  T.eq(
    "scrolling is not the presenter moving the cursor: it stays out of sight",
    vim.o.guicursor:find("OrgPresentHiddenCursor", 1, true) ~= nil,
    true
  )
  press("<Tab>")
  T.eq("and Tab goes to the first block of the page shown", vim.fn.getline("."), "row 1")
  press("gg")
  press("p")
  T.eq("and going back shows the page before from the top", vim.fn.line("w0"), 1)
  press("q")
end)

T.case("a slide taller than the window is shown a page at a time", function()
  local present = require("org-present")
  present.setup({})
  vim.cmd.enew()
  vim.bo.filetype = "org"
  local deck = { "* Long", "- first" }
  for i = 1, vim.o.lines + 6 do
    deck[#deck + 1] = "- item " .. i
  end
  vim.list_extend(deck, { "- last", "* Next" })
  vim.api.nvim_buf_set_lines(0, 0, -1, false, deck)
  vim.api.nvim_win_set_cursor(0, { 1, 0 })
  present.start()
  local state = require("org-present.presentation.session").current()
  local function visible()
    return vim.api.nvim_win_text_height(0, {}).all <= vim.api.nvim_win_get_height(0)
  end
  T.eq("it has more than one page, which the footer says", {
    #state.view.parts > 1,
    footer():match("▤  1/%d") ~= nil,
  }, { true, true })
  T.eq("each page fits the window, so there is nothing to scroll", visible(), true)
  T.eq("the first page starts with the first item", vim.fn.getline(state.view.first), "- first")
  T.eq(
    "and the rows of the other pages are hidden",
    vim.api.nvim_win_text_height(0, {}).all < vim.api.nvim_buf_line_count(0),
    true
  )
  local pages = #state.view.parts
  press("n")
  T.eq("n shows the next page of the same slide", { count(), footer():match("▤  2/%d") ~= nil }, {
    "1 / 2",
    true,
  })
  T.eq("which fits the window too", visible(), true)
  vim.cmd("normal! G")
  vim.api.nvim_exec_autocmds("CursorMoved", { buffer = 0 })
  T.eq(
    "the cursor stays on the page, however far it is sent",
    vim.api.nvim_win_get_cursor(0)[1] <= state.view.part.to,
    true
  )
  for _ = 3, pages do
    press("n")
  end
  T.eq("the last page ends with the last item", {
    footer():match("▤  " .. pages .. "/" .. pages) ~= nil,
    vim.fn.getline(state.view.part.to),
  }, { true, "- last" })
  press("n")
  T.eq("n after the last page goes to the next slide", count(), "2 / 2")
  press("p")
  T.eq(
    "and p back shows the last page of the slide before",
    footer():match("▤  " .. pages .. "/" .. pages) ~= nil,
    true
  )
  press("p")
  T.eq("p goes back a page at a time", footer():match("▤  " .. pages - 1 .. "/") ~= nil, true)
  press("q")
end)

T.case("a #+SPLIT line cuts a slide that would fit", function()
  T.deck({ "* Split", "- a", "- b", "#+SPLIT", "- c", "- d" })
  require("org-present").start()
  local state = require("org-present.presentation.session").current()
  T.eq("it has two pages, the footer says so", {
    #state.view.parts,
    footer():match("▤  1/2") ~= nil,
  }, { 2, true })
  T.eq("the first holds what is before the line", {
    vim.fn.getline(state.view.part.from),
    vim.fn.getline(state.view.part.to),
  }, { "- a", "- b" })
  press("n")
  T.eq("n turns to the second, which starts after it", {
    footer():match("▤  2/2") ~= nil,
    vim.fn.getline(state.view.part.from),
  }, { true, "- c" })
  press("p")
  T.eq("and p turns back", footer():match("▤  1/2") ~= nil, true)
  press("q")
end)

T.case("a slide that fits is not cut", function()
  T.deck({ "* Short", "- a", "- b" })
  require("org-present").start()
  T.eq("its footer shows no page", footer():find("▤", 1, true), nil)
  press("q")
end)

T.case("a step shows the page where what it adds starts", function()
  local present = require("org-present")
  present.setup({})
  vim.cmd.enew()
  vim.bo.filetype = "org"
  local deck = { "* Paced", "- first", "", "#+PAUSE" }
  for i = 1, vim.o.lines + 6 do
    deck[#deck + 1] = "- more " .. i
  end
  vim.api.nvim_buf_set_lines(0, 0, -1, false, deck)
  vim.api.nvim_win_set_cursor(0, { 1, 0 })
  present.start()
  press("n")
  T.eq("what the step adds follows the first item, on the first page", {
    footer():match("● ●") ~= nil,
    footer():match("▤  1/%d") ~= nil,
    vim.fn.getline(require("org-present.presentation.session").current().view.first),
  }, { true, true, "- first" })
  press("q")
end)

T.case("a step adds to the last page of the step before", function()
  local present = require("org-present")
  present.setup({})
  vim.cmd.enew()
  vim.bo.filetype = "org"
  local deck = { "* Paced" }
  for i = 1, vim.o.lines + 6 do
    deck[#deck + 1] = "- item " .. i
  end
  vim.list_extend(deck, { "#+PAUSE", "- extra" })
  vim.api.nvim_buf_set_lines(0, 0, -1, false, deck)
  vim.api.nvim_win_set_cursor(0, { 1, 0 })
  present.start()
  local state = require("org-present.presentation.session").current()
  local pages = #state.view.parts
  for _ = 1, pages - 1 do
    press("n")
  end
  press("n")
  T.eq("the step shown is the second, and its new row is in view", {
    footer():match("● ●") ~= nil,
    vim.api.nvim_win_call(0, function()
      return vim.fn.line("w$") == vim.api.nvim_buf_line_count(0)
        or vim.fn.getline(state.view.part.to) == "- extra"
    end),
  }, { true, true })
  press("q")
end)

T.case("the shade behind a slide hides the editor", function()
  require("org-present").setup({})
  vim.cmd.enew()
  vim.bo.filetype = "org"
  vim.api.nvim_buf_set_lines(0, 0, -1, false, { "* Slide", "text" })
  T.stub(vim.o, "winblend", 30)
  require("org-present").start()
  local shade = vim.iter(vim.api.nvim_list_wins()):find(function(win)
    local config = vim.api.nvim_win_get_config(win)
    return config.relative ~= "" and config.focusable == false and config.width == vim.o.columns
  end)
  T.eq(
    "it is there, and nothing of the editor shows through, whatever winblend is set",
    shade and vim.wo[shade].winblend,
    0
  )
  press("q")
end)

T.case("pictures are asked for again when the window settles", function()
  local present = require("org-present")
  local prefetch = require("org-present.screen.prefetch")
  present.setup({})
  vim.cmd.enew()
  vim.bo.filetype = "org"
  vim.api.nvim_buf_set_lines(0, 0, -1, false, { "* Slide", "text" })
  present.start()
  local asked = 0
  T.stub(prefetch, "start", function()
    asked = asked + 1
  end)
  for _ = 1, 3 do
    vim.api.nvim_exec_autocmds("VimResized", {})
  end
  T.eq("not at every step of a resize", asked, 0)
  vim.wait(1000, function()
    return asked > 0
  end)
  vim.wait(400)
  T.eq("once it has stopped", asked, 1)
  vim.api.nvim_exec_autocmds("VimResized", {})
  press("q")
  vim.wait(400)
  T.eq("and not for a presentation that has ended", asked, 1)
end)

T.case("pictures wanted before are forgotten when new ones are asked for", function()
  local present = require("org-present")
  local cache = require("org-present.machine.cache")
  present.setup({})
  vim.cmd.enew()
  vim.bo.filetype = "org"
  vim.api.nvim_buf_set_lines(0, 0, -1, false, { "* Slide", "text" })
  local forgot = 0
  T.stub(cache, "forget_later", function()
    forgot = forgot + 1
  end)
  present.start()
  T.eq("starting asks for pictures anew", forgot, 1)
  vim.api.nvim_exec_autocmds("ColorScheme", {})
  T.eq("and so does a new color scheme", forgot, 2)
  press("q")
end)

T.case("large titles made ahead of time, from the slide shown on", function()
  local present = require("org-present")
  local inscribe = require("org-present.machine.inscribe")
  local images = require("org-present.machine.images")
  T.stub(images, "ready", function()
    return true
  end)
  T.stub(inscribe, "font", function()
    return "/fonts/Mono.ttf"
  end)
  T.stub(images, "cell", function()
    return { width = 16, height = 36, scale = 2 }
  end)
  local asked = {}
  T.stub(inscribe, "get", function(spec)
    asked[#asked + 1] = { spec.text, spec.priority }
  end)
  present.setup({})
  vim.cmd.enew()
  vim.bo.filetype = "org"
  vim.api.nvim_buf_set_lines(0, 0, -1, false, { "* A", "a", "* B", "b", "* C", "c" })
  vim.api.nvim_win_set_cursor(0, { 3, 0 })
  present.start()
  local ahead = vim.tbl_map(
    function(ask)
      return ask[1]
    end,
    vim.tbl_filter(function(ask)
      return ask[2] == "later"
    end, asked)
  )
  T.eq("the slide shown asks for its title now", asked[1], { "B", nil })
  T.eq("and every title is made in the background, B on, then back to A", ahead, { "B", "C", "A" })
  press("q")
end)

T.case("a step is scrolled again when its pictures take their rows", function()
  local present = require("org-present")
  present.setup({})
  vim.cmd.enew()
  vim.bo.filetype = "org"
  local deck = { "* Late", "short", "#+PAUSE" }
  for i = 1, vim.o.lines - 10 do
    deck[#deck + 1] = "row " .. i
  end
  vim.api.nvim_buf_set_lines(0, 0, -1, false, deck)
  vim.api.nvim_win_set_cursor(0, { 1, 0 })
  present.start()
  local buf = vim.api.nvim_get_current_buf()
  -- Whether everything from the top of the window down fits in it: the end
  -- of the slide is shown.
  local function shows_end()
    return vim.api.nvim_win_call(0, function()
      local top = vim.fn.winsaveview().topline
      return vim.api.nvim_win_text_height(0, { start_row = top - 1 }).all
        <= vim.api.nvim_win_get_height(0)
    end)
  end
  vim.defer_fn(function()
    local blank = {}
    for i = 1, 12 do
      blank[i] = { { "" } }
    end
    vim.api.nvim_buf_set_extmark(buf, vim.api.nvim_create_namespace("test_late"), 0, 0, {
      virt_lines = blank,
    })
  end, 20)
  press("n")
  T.eq("what fits needs no scrolling at first", shows_end(), true)
  vim.wait(40)
  T.eq("rows added under it push the end out of the window", shows_end(), false)
  vim.wait(1000, shows_end)
  T.eq("and it is scrolled to again", shows_end(), true)
  vim.api.nvim_exec_autocmds("CursorMoved", { buffer = 0 })
  T.eq(
    "with the cursor still out of sight",
    vim.o.guicursor:find("OrgPresentHiddenCursor", 1, true) ~= nil,
    true
  )
  press("q")
end)

T.case("a deck with a duration", function()
  T.deck({ "#+DURATION: 30", "* One", "text", "* Two", "text" })
  require("org-present").start()
  T.eq(
    "the footer shows the clock against the time asked for",
    footer():match("^ %d%d:%d%d / 30:00 ") ~= nil,
    true
  )
  press("q")
  T.deck({ "* One", "text" })
  require("org-present").start()
  T.eq("without one it shows the clock alone", footer():match("^ %d%d:%d%d / ") == nil, true)
  press("q")
end)

T.case("a deck's list steps", function()
  T.deck({ "#+STARTUP: steplists", "* One", "- a", "- b", "- c" })
  require("org-present").start()
  T.eq(
    "#+STARTUP: steplists makes a step for each item",
    footer():match("● ○ ○") ~= nil,
    true
  )
  press("q")
end)

T.case("a line of a block escaped with a comma", function()
  require("org-present").setup({})
  vim.cmd.enew()
  vim.bo.filetype = "org"
  local deck = {
    "* Escaped",
    "#+begin_src sh",
    "echo escaped-ran",
    ",#+ a comment for sh",
    "#+end_src",
    "#+begin_src org",
    ",* Meu slide",
    ",#+TITLE: t",
    "#+end_src",
  }
  vim.api.nvim_buf_set_lines(0, 0, -1, false, deck)
  vim.api.nvim_win_set_cursor(0, { 1, 0 })
  require("org-present").start()
  T.eq("the deck is still one slide", count(), "1 / 1")
  local shown = table.concat(vim.api.nvim_buf_get_lines(0, 0, -1, false), "\n")
  T.eq(
    "a block shows the line as Org does, without the comma",
    { shown:find("\n* Meu slide\n#+TITLE: t\n", 1, true) ~= nil, shown:find(",*", 1, true) },
    { true }
  )
  press("<Tab>")
  press("r")
  vim.wait(3000, function()
    return output():find("escaped-ran", 1, true) ~= nil
  end, 20)
  vim.wait(250)
  T.eq(
    "and runs it without the comma too",
    { output():find("escaped-ran", 1, true) ~= nil, output():find("not found", 1, true) },
    { true }
  )
  press("q")
end)

T.case("the files a deck includes are read, and again when it is saved", function()
  local dir = vim.fn.tempname()
  vim.fn.mkdir(dir, "p")
  vim.fn.writefile({ "* Part", "from the part" }, dir .. "/part.org")
  vim.fn.writefile({ "* One", '#+INCLUDE: "part.org"', "* Two" }, dir .. "/deck.org")
  vim.cmd.edit(dir .. "/deck.org")
  vim.bo.filetype = "org"
  local source = vim.api.nvim_get_current_buf()
  require("org-present").start()
  T.eq("an included headline is a slide", require("org-present").current().total, 3)
  vim.fn.writefile({ "* Part", "* Another", "* And more" }, dir .. "/part.org")
  vim.api.nvim_buf_call(source, function()
    vim.cmd("silent write")
  end)
  T.eq("saving reads them again", require("org-present").current().total, 5)
  press("q")
end)

T.case("a syntax that conceals text does not show through what the slide hides", function()
  local group = vim.api.nvim_create_augroup("test_syntax_conceal", { clear = true })
  vim.api.nvim_create_autocmd("FileType", {
    group = group,
    pattern = "org",
    callback = function()
      vim.cmd([[syntax match TestDash /---/ conceal cchar=—]])
    end,
  })
  T.deck({ "* Rule", "| a | b |", "|---+---|", "| c | d |" })
  require("org-present").start()
  local rule
  for row = 1, vim.fn.line("$") do
    if vim.fn.getline(row):match("^|%-%-%-") then
      rule = row
    end
  end
  T.eq("the rule row's dashes are not concealed by the syntax", vim.fn.synconcealed(rule, 3)[1], 0)
  press("q")
  vim.api.nvim_del_augroup_by_id(group)
end)

T.case("the indent nvim-orgmode puts under headlines stays out of the slide", function()
  local ns = vim.api.nvim_create_namespace("test_org_indent")
  local on = {}
  local function indent(buf)
    vim.api.nvim_buf_clear_namespace(buf, ns, 0, -1)
    for row = 0, vim.api.nvim_buf_line_count(buf) - 1 do
      vim.api.nvim_buf_set_extmark(buf, ns, row, 0, {
        virt_text = { { "   " } },
        virt_text_pos = "inline",
      })
    end
  end
  -- As nvim-orgmode's: a change is answered later, even after a detach.
  T.stub(package.loaded, "orgmode.ui.virtual_indent", {
    new = function(_, buf)
      return {
        detach = function()
          on[buf] = nil
          vim.b[buf].org_indent_mode = false
          vim.api.nvim_buf_clear_namespace(buf, ns, 0, -1)
        end,
      }
    end,
  })
  local group = vim.api.nvim_create_augroup("test_org_indent", { clear = true })
  vim.api.nvim_create_autocmd("FileType", {
    group = group,
    pattern = "org",
    callback = function(ev)
      on[ev.buf] = true
      vim.b[ev.buf].org_indent_mode = true
      indent(ev.buf)
      vim.api.nvim_buf_attach(ev.buf, false, {
        on_lines = function()
          if not on[ev.buf] then
            return true
          end
          vim.schedule(function()
            if vim.api.nvim_buf_is_valid(ev.buf) then
              indent(ev.buf)
            end
          end)
        end,
      })
    end,
  })
  T.deck({ "* One", "** Part", "text", "#+begin_src lua", "print(1)", "#+end_src" })
  local source = vim.api.nvim_get_current_buf()
  require("org-present").start()
  vim.wait(50)
  local function marks(buf)
    return #vim.api.nvim_buf_get_extmarks(buf, ns, 0, -1, {})
  end
  T.eq("no row of the slide is indented", marks(0), 0)
  T.eq("the file being edited keeps its indent", marks(source) > 0, true)
  press("q")
  vim.api.nvim_del_augroup_by_id(group)
end)
