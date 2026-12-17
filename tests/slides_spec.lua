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

T.case("block fences", function()
  local blocks = require("org-present.blocks")
  local lines = {
    "text",
    "#+BEGIN_SRC Lua",
    "#+begin_quote",
    "#+end_src",
    "#+begin_quote",
    "said",
  }
  T.eq(
    "present: a block runs to its own end, one never closed to the last row",
    blocks.regions(lines),
    {
      { from = 2, to = 4, kind = "src", lang = "lua" },
      { from = 5, to = 6, kind = "quote", lang = "", open = true },
    }
  )
  local draw = require("org-present.draw")
  local rows, regions =
    draw.reflow({ "one two three", "#+begin_src", "one two three", "#+end_src" }, 7)
  T.eq("present: wrapping leaves blocks as written, and says where they went", { rows, regions }, {
    { "one two", "three", "#+begin_src", "one two three", "#+end_src" },
    { { from = 3, to = 5, kind = "src", lang = "" } },
  })
end)

T.case("comment blocks", function()
  local slides = require("org-present.slides").parse({
    "* One",
    "before",
    "#+begin_comment",
    "a note to myself",
    "text that looks like [[a link]] and *bold*",
    "#+end_comment",
    "#+begin_example",
    "kept",
    "#+end_example",
    "after",
  })
  T.eq(
    "present: a comment block is not drawn on the slide, an example block is",
    slides[1].steps,
    { { "before", "#+begin_example", "kept", "#+end_example", "after" } }
  )
end)

T.case("links", function()
  local markup = require("org-present.markup")
  local line = "see [[https://a.org/x_y_z][the *docs*]] and [[https://b.org]] or [[broken"
  local found = markup.links(line)
  T.eq(
    "present: a link with a description and one without are found, a broken one is not",
    #found,
    2
  )
  T.eq(
    "present: a described link shows its description",
    line:sub(found[1].shown, found[1].shown_last),
    "the *docs*"
  )
  T.eq(
    "present: one without shows its target",
    line:sub(found[2].shown, found[2].shown_last),
    "https://b.org"
  )
  T.eq(
    "present: unlink leaves what shows",
    markup.unlink(line),
    "see the *docs* and https://b.org or [[broken"
  )
  T.eq("present: a line with no link is itself", markup.unlink("plain [text]"), "plain [text]")
end)

T.case("symbols", function()
  local markup = require("org-present.markup")
  T.eq(
    "present: entities, braced scripts and a trailing line break are written as what they stand for",
    markup.pretty("H_{2}O costs \\alpha\\to\\beta, E=mc^{2}, x_{i+1} \\\\"),
    "H₂O costs α→β, E=mc², xᵢ₊₁ "
  )
  T.eq(
    "present: an underscore with no brace, a name that is no entity and a script with a letter that has no small form stay",
    markup.pretty("snake_case \\nonsense a_{zz} 10^{q}"),
    "snake_case \\nonsense a_{zz} 10^{q}"
  )
  T.eq(
    "present: a name is read whole: \\top is not \\to",
    markup.pretty("\\top and \\to"),
    "\\top and →"
  )
  T.eq("present: a brace pair after an entity goes with it", markup.pretty("\\alpha{}x"), "αx")
  T.eq(
    "present: a script needs something before it",
    markup.pretty("_{2} and ^{2}"),
    "_{2} and ^{2}"
  )
  local found = markup.symbols("a \\to b")
  T.eq(
    "present: each symbol says where it is",
    { found[1].first, found[1].last, found[1].text },
    { 3, 5, "→" }
  )
end)

T.case("a step for each list item", function()
  local slides = require("org-present.slides")
  local rows = { "intro", "- a", "- b", "  - nested", "- c", "after" }
  T.eq("present: without the option a list is one step", #slides.steps(rows), 1)
  T.eq(
    "present: each item after the first is a step, with what came before and the item's own",
    slides.steps(rows, true),
    {
      { "intro", "- a" },
      { "intro", "- a", "- b", "  - nested" },
      { "intro", "- a", "- b", "  - nested", "- c", "after" },
    }
  )
  T.eq("present: numbered items too", #slides.steps({ "1. a", "2. b", "3. c" }, true), 3)
  T.eq("present: a single item is not split", #slides.steps({ "- only" }, true), 1)
  T.eq(
    "present: two lists with text between are each walked",
    slides.steps({
      "- a",
      "- b",
      "text",
      "- c",
      "- d",
    }, true),
    {
      { "- a" },
      { "- a", "- b", "text", "- c" },
      { "- a", "- b", "text", "- c", "- d" },
    }
  )
  T.eq(
    "present: a #+PAUSE before an item does not make an empty step",
    slides.steps({
      "- a",
      "#+PAUSE",
      "- b",
      "- c",
    }, true),
    {
      { "- a" },
      { "- a", "- b" },
      { "- a", "- b", "- c" },
    }
  )
  T.eq("present: items in a block are code, not a list", #slides.steps({
    "#+begin_src org",
    "- a",
    "- b",
    "#+end_src",
  }, true), 1)
  T.eq(
    "present: a continuation line goes with its item",
    slides.steps({
      "- a",
      "- b",
      "  more of b",
      "- c",
    }, true)[2],
    { "- a", "- b", "  more of b" }
  )

  local deck = { "* One", "- a", "- b" }
  local function count(lines, opts)
    return #slides.parse(lines, 1, opts)[1].steps
  end
  T.eq("present: the option turns it on for every slide", count(deck, { step_lists = true }), 2)
  T.eq("present: and off by default", count(deck), 1)
  T.eq(
    "present: #+STARTUP: steplists turns it on for a file",
    count(vim.list_extend({ "#+STARTUP: steplists" }, deck)),
    2
  )
  T.eq(
    "present: nosteplists turns it off for a file, over the option",
    count(vim.list_extend({ "#+STARTUP: nosteplists" }, deck), { step_lists = true }),
    1
  )
end)

T.case("lit lines of a block", function()
  local blocks = require("org-present.blocks")
  local regions = blocks.regions({
    "#+begin_src lua :hl 1,3-4;6",
    "x",
    "#+end_src",
    "#+begin_src lua",
    "y",
    "#+end_src",
  })
  T.eq(
    "present: :hl on the #+begin line is read",
    { regions[1].hl, regions[2].hl },
    { "1,3-4;6", nil }
  )
  T.eq("present: a language is still the first word", regions[1].lang, "lua")
  T.eq("present: groups are told apart by a semicolon", blocks.groups("1,3-4;6"), { "1,3-4", "6" })
  T.eq("present: a group names single lines and ranges", blocks.focus("1,3-4"), {
    [1] = true,
    [3] = true,
    [4] = true,
  })
  T.eq("present: what is not a number is ignored", blocks.focus("a,2,x-3,"), { [2] = true })

  local slides = require("org-present.slides")
  local steps = slides.steps({
    "intro",
    "#+begin_src lua :hl 1;2-3",
    "a",
    "b",
    "c",
    "#+end_src",
    "after",
  })
  T.eq("present: a block with two groups is shown twice, a group each", steps, {
    { "intro", "#+begin_src lua :hl 1", "a", "b", "c", "#+end_src" },
    { "intro", "#+begin_src lua :hl 2-3", "a", "b", "c", "#+end_src", "after" },
  })
  T.eq("present: a block with one group is one step", #slides.steps({
    "#+begin_src lua :hl 2",
    "a",
    "b",
    "#+end_src",
  }), 1)
  T.eq("present: with a #+PAUSE after it, its steps come first", #slides.steps({
    "#+begin_src lua :hl 1;2",
    "a",
    "b",
    "#+end_src",
    "#+PAUSE",
    "more",
  }), 3)
  T.eq("present: a block that is not closed is left alone", #slides.steps({
    "#+begin_src lua :hl 1;2",
    "a",
  }), 1)
end)

T.case("duration", function()
  local duration = require("org-present.slides").duration
  T.eq("present: a number is minutes", duration({ "#+DURATION: 30" }), 1800)
  T.eq(
    "present: with a unit",
    { duration({ "#+DURATION: 45 min" }), duration({ "#+duration: 5m" }) },
    { 2700, 300 }
  )
  T.eq("present: hours and minutes", duration({ "#+DURATION: 1:30" }), 5400)
  T.eq("present: nothing, zero or nonsense is no duration", {
    duration({ "* x" }),
    duration({ "#+DURATION: 0" }),
    duration({ "#+DURATION: soon" }),
    duration({ "#+DURATION: 20 hours" }),
  }, {})
end)

T.case("#+INCLUDE", function()
  local slides = require("org-present.slides")
  local dir = vim.fn.tempname()
  vim.fn.mkdir(dir .. "/parts/deeper", "p")
  vim.fn.writefile({ "* Included", "text from a file" }, dir .. "/parts/part.org")
  vim.fn.writefile({ "alpha", "beta", "gamma", "delta" }, dir .. "/letters.txt")
  vim.fn.writefile({ '#+INCLUDE: "deeper/leaf.org"', "after the leaf" }, dir .. "/parts/nested.org")
  vim.fn.writefile({ "* Leaf" }, dir .. "/parts/deeper/leaf.org")
  vim.fn.writefile({ '#+INCLUDE: "loop.org"' }, dir .. "/loop.org")

  local function parse(lines)
    return slides.parse(lines, 1, { dir = dir })
  end
  local deck = parse({
    "* One",
    '#+INCLUDE: "parts/part.org"',
    "* Two",
    "text",
  })
  T.eq(
    "present: an included file's headlines are slides, in place",
    vim.tbl_map(function(slide)
      return slide.title
    end, deck),
    { "One", "Included", "Two" }
  )
  T.eq(
    "present: and a slide's row is a row of the file that is open",
    vim.tbl_map(function(slide)
      return slide.row
    end, deck),
    { 1, 2, 3 }
  )
  T.eq("present: the included text is the slide's", deck[2].steps[1], { "text from a file" })

  local function first_step(lines)
    return parse(vim.list_extend({ "* S" }, lines))[1].steps[1]
  end
  T.eq(
    "present: src puts a file in a block of that language",
    first_step({
      '#+INCLUDE: "letters.txt" src text',
    }),
    { "#+begin_src text", "alpha", "beta", "gamma", "delta", "#+end_src" }
  )
  T.eq(
    "present: example and quote do too",
    first_step({
      '#+INCLUDE: "letters.txt" example',
    })[1],
    "#+begin_example"
  )
  T.eq(
    "present: :lines names the lines, the last one left out",
    first_step({
      '#+INCLUDE: "letters.txt" example :lines "2-4"',
    }),
    { "#+begin_example", "beta", "gamma", "#+end_example" }
  )
  T.eq("present: a range can be open at either end", {
    first_step({ '#+INCLUDE: "letters.txt" example :lines "3-"' })[2],
    first_step({ '#+INCLUDE: "letters.txt" example :lines "-2"' })[2],
  }, { "gamma", "alpha" })
  T.eq(
    "present: an included file's own includes are relative to it",
    vim.tbl_map(function(slide)
      return slide.title
    end, parse({ '#+INCLUDE: "parts/nested.org"' })),
    { "Leaf" }
  )
  T.eq(
    "present: a file that is not there says so",
    first_step({
      '#+INCLUDE: "nowhere.org"',
    }),
    { "[#+INCLUDE: nowhere.org not found]" }
  )
  T.eq("present: a file that includes itself does not loop", first_step({
    '#+INCLUDE: "loop.org"',
  })[1]:find("includes itself", 1, true) ~= nil, true)
  T.eq(
    "present: an absolute path works",
    first_step({
      '#+INCLUDE: "' .. dir .. '/letters.txt" example :lines "1-2"',
    })[2],
    "alpha"
  )
  T.eq(
    "present: an include shown inside a block is text, not an include",
    first_step({
      "#+begin_src org",
      '#+INCLUDE: "letters.txt"',
      "#+end_src",
    }),
    { "#+begin_src org", '#+INCLUDE: "letters.txt"', "#+end_src" }
  )
  T.eq(
    "present: without a folder, an include line is left out as any keyword is",
    slides.parse({
      "* S",
      '#+INCLUDE: "letters.txt"',
      "text",
    })[1].steps[1],
    { "text" }
  )
end)

T.case("what a block holds", function()
  local slides = require("org-present.slides")
  T.eq(
    "present: keywords and drawers inside a block are shown, outside they are not",
    slides.parse({
      "* S",
      "#+NAME: gone",
      "#+begin_src org",
      "#+TITLE: shown",
      ":PROPERTIES:",
      ":ID: 1",
      ":END:",
      "#+end_src",
      ":LOGBOOK:",
      "gone too",
      ":END:",
    })[1].steps[1],
    { "#+begin_src org", "#+TITLE: shown", ":PROPERTIES:", ":ID: 1", ":END:", "#+end_src" }
  )
end)

T.case("a line escaped with a comma", function()
  local slides = require("org-present.slides")
  local blocks = require("org-present.blocks")
  local deck = {
    "* S",
    "#+begin_src org",
    ",* Not a slide",
    ",#+TITLE: nor a keyword",
    ",,* two commas",
    "  ,* indented",
    ", * a space after the comma is not an escape",
    "#+end_src",
    "* Next",
  }
  T.eq(
    "an escaped headline in a block does not start a slide, and is kept as written",
    { #slides.parse(deck), slides.parse(deck)[1].steps[1] },
    { 2, { unpack(deck, 2, 8) } }
  )
  local rows = { ",* outside", "#+begin_src org", ",* in", ",#+end_src", "#+end_src", ",* after" }
  local regions = blocks.regions(rows)
  T.eq(
    "an escaped #+end_ does not close the block it is in",
    { regions[1].from, regions[1].to },
    { 2, 5 }
  )
  T.eq(
    "one comma comes off a line of a src block, and no other line changes",
    blocks.unescape(rows, regions),
    { ",* outside", "#+begin_src org", "* in", "#+end_src", "#+end_src", ",* after" }
  )
  local example = {
    "#+begin_example",
    ",#+begin_quote",
    ",,* x",
    "  ,* y",
    ", * z",
    "#+end_example",
  }
  T.eq(
    "an example block is unescaped too, one comma at a time, indent kept",
    blocks.unescape(example, blocks.regions(example)),
    { "#+begin_example", "#+begin_quote", ",* x", "  * y", ", * z", "#+end_example" }
  )
  local quote = { "#+begin_quote", ",* kept", "#+end_quote" }
  T.eq("a quote is left as written", blocks.unescape(quote, blocks.regions(quote)), quote)
  local open = { "#+begin_src org", ",* kept" }
  T.eq("a block left open is left as written", blocks.unescape(open, blocks.regions(open)), open)
end)
