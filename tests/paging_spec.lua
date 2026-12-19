local T = require("helpers")
local blocks = require("org-present.pure.blocks")
local paging = require("org-present.pure.paging")

local function heights(lines)
  local out = {}
  for row = 1, #lines do
    out[row] = 1
  end
  return out
end

local function pages(lines, room, high)
  local h = heights(lines)
  for row, rows in pairs(high or {}) do
    h[row] = rows
  end
  return vim.tbl_map(function(page)
    return { page.from, page.to }
  end, paging.pages(lines, 1, blocks.regions(lines), h, room))
end

T.case("where a page may start", function()
  local lines = {
    "intro",
    "more of it",
    "",
    "- one",
    "  continued",
    "- two",
    "#+begin_src lua",
    "x",
    "#+end_src",
    "| a | b |",
    "| c | d |",
    "text after",
  }
  local at = paging.breaks(lines, 1, blocks.regions(lines))
  T.eq("a row after another of a paragraph is a loose break", at[2], 2)
  T.eq("a blank row is no start", at[3], nil)
  T.eq("a paragraph after a blank row is a clean one", at[4], 1)
  T.eq("a line a list item goes on with is a loose one", at[5], 2)
  T.eq("an item of the list is a clean one", at[6], 1)
  T.eq("a block starts a clean page", at[7], 1)
  T.eq("and its rows inside are never cut", { at[8], at[9] }, {})
  T.eq("a table starts one", at[10], 1)
  T.eq("its rows after the first are never cut", at[11], nil)
  T.eq("what follows a table starts one", at[12], 1)
  T.eq("the first row is no break, it starts the first page", at[1], nil)
end)

T.case("a headline stays with what it heads", function()
  local lines = { "text", "", "** Part", "", "under it", "more" }
  local at = paging.breaks(lines, 1, {})
  T.eq("the headline starts a page", at[3], 1)
  T.eq("what is under it does not", at[5], 2)
end)

T.case("a picture stands apart from the rows around it", function()
  local lines = { "text", "[[file:a.png]]", "text" }
  local at = paging.breaks(lines, 1, {})
  T.eq("before it and after it", { at[2], at[3] }, { 1, 1 })
end)

T.case("pages that fit the room", function()
  local lines = { "a", "", "b", "", "c", "", "d" }
  T.eq("a slide that fits is one page", pages(lines, 10), { { 1, 7 } })
  T.eq("a page ends at the last clean break that fits", pages(lines, 4), {
    { 1, 3 },
    { 5, 7 },
  })
  T.eq("the blank rows at the edges of a page are left out", pages(lines, 2), {
    { 1, 1 },
    { 3, 3 },
    { 5, 5 },
    { 7, 7 },
  })
end)

T.case("pages count the rows each takes on the screen", function()
  local lines = { "a", "b", "", "c", "d" }
  T.eq("a row that is taller moves the break", pages(lines, 5, { [2] = 3 }), {
    { 1, 2 },
    { 4, 5 },
  })
end)

T.case("a thing taller than the room stays whole", function()
  local lines = { "before", "", "#+begin_src lua", "x", "y", "z", "#+end_src", "", "after" }
  T.eq("it has a page of its own, to be scrolled", pages(lines, 3), {
    { 1, 1 },
    { 3, 7 },
    { 9, 9 },
  })
end)

T.case("a paragraph taller than the room is cut between its rows", function()
  local lines = { "one", "two", "three", "four", "five" }
  T.eq("when it has no clean break", pages(lines, 2), {
    { 1, 2 },
    { 3, 4 },
    { 5, 5 },
  })
end)

T.case("a clean break is preferred to a loose one", function()
  local lines = { "a", "b", "", "c", "d", "e" }
  T.eq("even when the loose one would fill the page", pages(lines, 5), {
    { 1, 2 },
    { 4, 6 },
  })
end)

T.case("a table is not cut", function()
  local lines = { "x", "| a |", "| b |", "| c |", "y" }
  T.eq("it moves whole to the next page", pages(lines, 3), {
    { 1, 1 },
    { 2, 4 },
    { 5, 5 },
  })
end)

T.case("a #+SPLIT line ends a page, whatever the room", function()
  local lines = { "a", "b", "#+SPLIT", "c", "d" }
  T.eq("the rows before and after are two pages, the line on neither", pages(lines, 50), {
    { 1, 2 },
    { 4, 5 },
  })
  T.eq("in any case, and with spaces around it", pages({ "a", "  #+split  ", "b" }, 50), {
    { 1, 1 },
    { 3, 3 },
  })
  T.eq(
    "an Org comment says it too, which Org takes where a #+ line is not",
    pages({ "a", "# SPLIT", "b" }, 50),
    {
      { 1, 1 },
      { 3, 3 },
    }
  )
  T.eq("another comment is only text", pages({ "a", "# split the cost", "b" }, 50), { { 1, 3 } })
  T.eq("two in a row make no empty page", pages({ "a", "#+SPLIT", "#+SPLIT", "b" }, 50), {
    { 1, 1 },
    { 4, 4 },
  })
  T.eq(
    "nor one with only a blank row between them",
    pages({ "a", "#+SPLIT", "", "#+SPLIT", "b" }, 50),
    {
      { 1, 1 },
      { 5, 5 },
    }
  )
  T.eq("one at the start or the end is no page either", pages({ "#+SPLIT", "a", "#+SPLIT" }, 50), {
    { 2, 2 },
  })
  T.eq(
    "the room still cuts a page that is too tall",
    pages({ "a", "", "b", "", "c", "#+SPLIT", "d" }, 2),
    {
      { 1, 1 },
      { 3, 3 },
      { 5, 5 },
      { 7, 7 },
    }
  )
  T.eq(
    "a line in a block is code",
    pages({ "#+begin_src org", "#+SPLIT", "#+end_src" }, 50),
    { { 1, 3 } }
  )
end)
