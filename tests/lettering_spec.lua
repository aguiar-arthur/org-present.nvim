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
  T.eq("present: and the folder", vim.uv.fs_stat(require("org-present.cache").dir()), nil)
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

T.case("pictures made a few at a time, the slide's first", function()
  local cache = require("org-present.cache")
  local dir = vim.fn.tempname()
  vim.fn.mkdir(dir, "p")
  vim.wait(5000, function()
    return cache.pending() == 0
  end)
  T.stub(cache, "limit", 2)
  local started, finish = {}, {}
  local function make(name, priority)
    return cache.request(vim.fs.joinpath(dir, name .. ".png"), function(tmp, done)
      started[#started + 1] = name
      finish[name] = function()
        vim.fn.writefile({ "png" }, tmp)
        done(true)
      end
    end, nil, priority)
  end
  local function finished(name, count)
    finish[name]()
    vim.wait(1000, function()
      return #started >= count
    end)
  end
  for _, name in ipairs({ "a", "b", "c", "d" }) do
    make(name, "later")
  end
  make("now")
  T.eq("present: only as many as the limit start at once", started, { "a", "b" })
  make("d")
  finished("a", 3)
  T.eq("present: one asked for now goes before the ones made ahead", started[3], "now")
  finished("b", 4)
  T.eq("present: and a waiting one asked for later moves up with it", started[4], "d")
  finished("now", 5)
  T.eq("present: the others follow in order", started[5], "c")
  for _, name in ipairs({ "c", "d" }) do
    finish[name]()
  end
  vim.wait(1000, function()
    return make("c") ~= nil
  end)
  T.eq("present: a made picture is found, not made again", #started, 5)
end)
