local T = require("helpers")
local include = require("org-present.pure.include")
local slides = require("org-present.pure.slides")

-- Files that are not on the disk: a deck is read from what the test says.
---@param files table<string, string[]>
local function fake(files)
  local asked = {}
  return function(path)
    asked[#asked + 1] = path
    return files[path]
  end, asked
end

T.case("an include read through a function", function()
  local read, asked = fake({
    ["/deck/part.org"] = { "* From the part", "text" },
    ["/deck/code/add.lua"] = { "local a = 1", "return a", "-- end" },
  })
  local lines, origin = include.expand({
    "* One",
    '#+INCLUDE: "part.org"',
    '#+INCLUDE: "code/add.lua" src lua :lines "1-3"',
  }, "/deck", read)
  T.eq("the file's lines take the place of the include", lines, {
    "* One",
    "* From the part",
    "text",
    "#+begin_src lua",
    "local a = 1",
    "return a",
    "#+end_src",
  })
  T.eq("each line knows the row it came from", origin, { 1, 2, 2, 3, 3, 3, 3 })
  T.eq("paths are asked for relative to the deck's folder", asked, {
    "/deck/part.org",
    "/deck/code/add.lua",
  })
end)

T.case("an include that cannot be read", function()
  local read =
    fake({ ["/deck/a.org"] = { '#+INCLUDE: "b.org"' }, ["/deck/b.org"] = { '#+INCLUDE: "a.org"' } })
  T.eq(
    "a missing file is a line saying so",
    include.expand({ '#+INCLUDE: "gone.org"' }, "/deck", read),
    { "[#+INCLUDE: gone.org not found]" }
  )
  T.eq(
    "files that include each other stop at the second visit",
    include.expand({ '#+INCLUDE: "a.org"' }, "/deck", read),
    { "[#+INCLUDE: a.org includes itself, or is nested too deep]" }
  )
end)

T.case("slides read through a function", function()
  local read = fake({ ["/deck/part.org"] = { "* Two", "body" } })
  local parsed = slides.parse(
    { "* One", '#+INCLUDE: "part.org"' },
    1,
    { dir = "/deck", read = read }
  )
  T.eq("the included headline is a slide of its own", { #parsed, parsed[2].title }, { 2, "Two" })
end)
