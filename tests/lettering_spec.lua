local T = require("helpers")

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
  local path = lettering.path(spec)
  T.eq("a picture is kept in Neovim's cache", vim.startswith(path, vim.fn.stdpath("cache")), true)
  T.eq(
    "by what it shows",
    path == lettering.path(vim.tbl_extend("force", spec, { text = "Other" })),
    false
  )
  T.eq(
    "title_font is an option",
    require("org-present.config").merge({ title_font = "/f.ttf" }).title_font,
    "/f.ttf"
  )
  T.eq(
    "a heading's text, without stars, keyword and tags",
    { require("org-present.slides").heading("** TODO The *fix* :work:") },
    { 2, "The fix" }
  )
  T.eq("a line that is no heading", require("org-present.slides").heading("text"), nil)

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
    "a picture not made yet is not there at once",
    lettering.get(fresh, function(p)
      made[#made + 1] = p
    end),
    nil
  )
  vim.wait(1000, function()
    return #made > 0
  end)
  T.eq("once made, the caller is told where", made[1], lettering.path(fresh))
  T.eq("the text goes to magick on its input", stdin[1], "Fresh")
  T.eq(
    "and it is found at once next time, made only once",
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
  T.eq("a picture that cannot be made is reported", made[2], "failed")
  lettering.get(broken)
  T.eq("and not tried again", calls, 2)
  T.eq("clearing the cache removes its pictures", lettering.clear(), 1)
  T.eq("and the folder", vim.uv.fs_stat(require("org-present.cache").dir()), nil)
  lettering.get(broken)
  T.eq("and forgets what failed, to try it again", calls, 3)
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
  T.eq("a font file is used as it is", lettering.font(file), file)
  T.eq("a file that is not there is no font", lettering.font("/no/such/font.ttf"), nil)
  T.eq("and is not looked up by name", asked, {})
  T.eq("no font set asks fontconfig for monospace bold", lettering.font(""), file)
  T.eq("a name is asked of fontconfig", lettering.font("Test Mono:bold"), file)
  T.eq("by any of the names fontconfig gives it", lettering.font("testmono nf"), file)
  T.eq(
    "a font fontconfig does not have is no font, not the one it offers instead",
    lettering.font("Other Mono:bold"),
    nil
  )
  lettering.font("")
  T.eq("once each", asked, { "monospace:bold", "Test Mono:bold", "testmono nf", "Other Mono:bold" })
  local cache = vim.fn.tempname()
  T.stub(vim.fn, "stdpath", function()
    return cache
  end)
  lettering.clear()
  lettering.font("")
  T.eq("until the cache is cleared", asked[#asked], "monospace:bold")
  T.eq("which :OrgPresentClearCache does", vim.fn.exists(":OrgPresentClearCache"), 2)

  local configure = require("org-present.config")
  T.eq("titles are large unless asked", configure.merge().titles, "large")
  T.eq("or text", configure.merge({ titles = "text" }).titles, "text")
  local ok, err = pcall(configure.merge, { titles = "huge" })
  T.eq("and nothing else", { ok, err }, {
    false,
    'org-present: titles must be "large" or "text", not "huge"',
  })
end)
