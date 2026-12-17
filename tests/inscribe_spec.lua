local T = require("helpers")

T.case("large titles made as pictures", function()
  local lettering = require("org-present.pure.lettering")
  local inscribe = require("org-present.machine.inscribe")
  local cell = { width = 16, height = 36, scale = 2 }
  local spec = {
    text = "How it works",
    font = "/fonts/Mono.ttf",
    fg = 0xff79c6,
    bg = 0x282a36,
    rows = 3,
    cell = cell,
  }
  local path = inscribe.path(spec)
  T.eq("a picture is kept in Neovim's cache", vim.startswith(path, vim.fn.stdpath("cache")), true)
  T.eq(
    "by what it shows",
    path == inscribe.path(vim.tbl_extend("force", spec, { text = "Other" })),
    false
  )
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
    inscribe.get(fresh, function(p)
      made[#made + 1] = p
    end),
    nil
  )
  vim.wait(1000, function()
    return #made > 0
  end)
  T.eq("once made, the caller is told where", made[1], inscribe.path(fresh))
  T.eq("the text goes to magick on its input", stdin[1], "Fresh")
  T.eq(
    "and it is found at once next time, made only once",
    { inscribe.get(fresh), calls },
    { made[1], 1 }
  )
  local broken = vim.tbl_extend("force", spec, { text = "Broken" })
  inscribe.get(broken, function(p)
    made[#made + 1] = p or "failed"
  end)
  vim.wait(1000, function()
    return #made > 1
  end)
  T.eq("a picture that cannot be made is reported", made[2], "failed")
  inscribe.get(broken)
  T.eq("and not tried again", calls, 2)
  T.eq("clearing the cache removes its pictures", inscribe.clear(), 1)
  T.eq("and the folder", vim.uv.fs_stat(require("org-present.machine.cache").dir()), nil)
  inscribe.get(broken)
  T.eq("and forgets what failed, to try it again", calls, 3)
end)

T.case("the font for large titles", function()
  local inscribe = require("org-present.machine.inscribe")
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
  T.eq("a font file is used as it is", inscribe.font(file), file)
  T.eq("a file that is not there is no font", inscribe.font("/no/such/font.ttf"), nil)
  T.eq("and is not looked up by name", asked, {})
  T.eq("no font set asks fontconfig for monospace bold", inscribe.font(""), file)
  T.eq("a name is asked of fontconfig", inscribe.font("Test Mono:bold"), file)
  T.eq("by any of the names fontconfig gives it", inscribe.font("testmono nf"), file)
  T.eq(
    "a font fontconfig does not have is no font, not the one it offers instead",
    inscribe.font("Other Mono:bold"),
    nil
  )
  inscribe.font("")
  T.eq("once each", asked, { "monospace:bold", "Test Mono:bold", "testmono nf", "Other Mono:bold" })
  local cache = vim.fn.tempname()
  T.stub(vim.fn, "stdpath", function()
    return cache
  end)
  inscribe.clear()
  inscribe.font("")
  T.eq("until the cache is cleared", asked[#asked], "monospace:bold")
  T.eq("which :OrgPresentClearCache does", vim.fn.exists(":OrgPresentClearCache"), 2)
end)
