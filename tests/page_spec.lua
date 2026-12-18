local T = require("helpers")
local slides = require("org-present.pure.slides")
local page = require("org-present.screen.page")

-- No window, no pictures: a page is made from the slide and the room it has.
local deck = slides.parse({
  "#+TITLE: Deck",
  "#+AUTHOR: Me",
  "* Why",
  "one",
  "#+PAUSE",
  "two",
  "#+begin_src org",
  ",* Shown as a headline",
  "#+end_src",
})
local ctx = { width = 40, height = 20 }

T.case("the page of a slide", function()
  local first = page.compose(deck[2], 1, ctx)
  T.eq("the text starts under the title's rows", first.lines[first.first], "one")
  T.eq("and the rows above it are empty, for the title to be drawn on", {
    vim.iter(first.lines):take(first.first - 1):all(function(row)
      return row == ""
    end),
    #first.lines,
  }, { true, first.first })
  T.eq(
    "a step before the last shows less",
    #first.lines < #page.compose(deck[2], 2, ctx).lines,
    true
  )
  local second = page.compose(deck[2], 2, ctx)
  T.eq("the next step keeps what the one before showed", {
    second.lines[second.first],
    second.lines[second.first + 1],
  }, { "one", "two" })
  T.eq(
    "a block is found where it is on the page",
    vim.tbl_map(function(region)
      return { region.kind, region.lang, region.from - second.first, region.to - second.first }
    end, second.regions),
    { { "src", "org", 2, 4 } }
  )
  T.eq(
    "and its lines are shown without the comma that kept them from being a headline",
    second.lines[second.regions[1].from + 1],
    "* Shown as a headline"
  )
  T.eq("a slide with no formulas has no pictures in its text", second.found, {})
end)

T.case("the page of a cover", function()
  local short = page.compose(deck[1], 1, ctx)
  local tall = page.compose(deck[1], 1, { width = 40, height = 40 })
  T.eq("the text starts at the top: a cover has none", { short.first, short.found }, { 1, nil })
  T.eq(
    "a taller window leaves more room above the title, half of what it gained",
    #tall.lines - #short.lines,
    10
  )
end)

T.case("a headline drawn large", function()
  T.eq("one level below the slide's", page.large_heading(1, "** Sub *x*"), "Sub x")
  T.eq("and says which task it was", { page.large_heading(1, "** TODO Sub") }, { "Sub", "TODO" })
  T.eq("not the slide's own level", page.large_heading(1, "* Top"), nil)
  T.eq("nor a deeper one", page.large_heading(1, "*** Deep"), nil)
  T.eq("and it follows the level slides are at", page.large_heading(2, "*** Sub"), "Sub")
end)

T.case("a task's state leads the title of its slide", function()
  local draw = require("org-present.pure.draw")
  T.eq("a task that is open", draw.task_title("Write", "TODO"), "○ Write")
  T.eq("one that is done", draw.task_title("Write", "DONE"), "✓ Write")
  T.eq("one that was dropped", draw.task_title("Write", "CANCELLED"), "✗ Write")
  T.eq("a slide that is no task", draw.task_title("Write"), "Write")
  local tasks = slides.parse({ "* DONE Shipped", "x" })
  local made = page.compose(tasks[1], 1, ctx)
  T.eq(
    "it is in the band the page draws",
    vim.inspect(made.decor):find("✓ Shipped", 1, true) ~= nil,
    true
  )
end)
