local T = require("helpers")

T.case("large titles", function()
  local lettering = require("org-present.pure.lettering")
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
  T.eq("the picture is the text, in its colors and font", {
    args[1],
    args[3],
    args[5],
    args[7],
    args[10],
  }, { "magick", "#282a36", "#ff79c6", "/fonts/Mono.ttf", "label:@-" })
  for _, title in ipairs({ "Uso %w e %h", "@/etc/hosts" }) do
    T.eq(
      ("%q reaches magick as text, not as escapes or a file to read"):format(title),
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
  T.eq("its font fills about 60% of the rows' height", args[9], "66")
  T.eq(
    "it is a whole number of cells wide and exactly the rows tall",
    args[14],
    "%[fx:ceil(w/16)*16]x108"
  )
  T.eq("and written where asked", args[#args], "/out.png")
  T.eq(
    "a monospace character takes about 2.5 cells at 3 rows",
    lettering.columns(3, cell),
    66 * 0.6 / 16
  )
  T.eq("a picture is kept as what it shows", {
    #lettering.key(spec),
    lettering.key(spec) == lettering.key(vim.tbl_extend("force", spec, { text = "Other" })),
    lettering.key(spec) == lettering.key(vim.tbl_extend("force", {}, spec)),
  }, { 32, false, true })
  T.eq(
    "title_font is an option",
    require("org-present.pure.config").merge({ title_font = "/f.ttf" }).title_font,
    "/f.ttf"
  )
  T.eq(
    "a heading's text, without stars, keyword and tags, and the keyword on its own",
    { require("org-present.pure.slides").heading("** TODO The *fix* :work:") },
    { 2, "The fix", "TODO" }
  )
  T.eq("a line that is no heading", require("org-present.pure.slides").heading("text"), nil)
end)

T.case("the titles option", function()
  local configure = require("org-present.pure.config")
  T.eq("titles are large unless asked", configure.merge().titles, "large")
  T.eq("or text", configure.merge({ titles = "text" }).titles, "text")
  local ok, err = pcall(configure.merge, { titles = "huge" })
  T.eq("and nothing else", { ok, err }, {
    false,
    'org-present: titles must be "large" or "text", not "huge"',
  })
end)
