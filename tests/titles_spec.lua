local T = require("helpers")
local press = T.press

T.case("large titles and headings", function()
  local placed, pending = T.snacks(), {}
  local made = {}
  T.lettering({
    get = function(spec, done)
      if made[spec.text] then
        return "/big/" .. spec.text
      end
      pending[#pending + 1] = function()
        made[spec.text] = true
        if done then
          done("/big/" .. spec.text)
        end
      end
    end,
  })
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
    seen[p.file] = p.opts.max_height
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
  local placed, pending, made = T.snacks({ rows = 2 }), {}, {}
  T.lettering({
    get = function(spec, done)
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
    end,
  })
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
    return #placed > 0
  end)
  local tall = {}
  for _, p in ipairs(placed) do
    tall[p.file] = p.opts.max_height
  end
  T.eq("the cover's title is four rows tall, author and date two", tall, {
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
  local placed, notified = T.snacks(), {}
  local ready = true
  T.lettering({
    ready = function()
      return ready
    end,
  })
  local function files()
    return vim.tbl_map(function(p)
      return p.file
    end, placed)
  end
  local function forget()
    for i = #placed, 1, -1 do
      placed[i] = nil
    end
  end
  T.stub(vim, "notify", function(msg)
    notified[#notified + 1] = msg
  end)
  vim.cmd.enew()
  vim.bo.filetype = "org"
  vim.api.nvim_buf_set_lines(0, 0, -1, false, { "* Why", "text" })
  vim.cmd("OrgPresent text")
  T.eq(":OrgPresent text draws the title as text", #placed, 0)
  press("T")
  T.eq("T draws it large", files(), { "/big/Why" })
  forget()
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
  T.snacks()
  T.lettering({
    get = function(spec)
      asked[#asked + 1] = spec.text == "Why" and spec.fg or nil
      return "/big/" .. spec.text
    end,
  })
  vim.cmd.enew()
  vim.bo.filetype = "org"
  vim.api.nvim_buf_set_lines(0, 0, -1, false, { "* Why", "text" })
  require("org-present").start()
  vim.api.nvim_set_hl(0, "OrgPresentTitle", { bg = 0x222222 })
  vim.api.nvim_exec_autocmds("ColorScheme", {})
  T.eq("a new color scheme draws the title again, in its colors", asked[#asked], 0x222222)
  press("q")
  vim.api.nvim_set_hl(0, "OrgPresentTitle", {})
  require("org-present.screen.highlights").apply({})
end)

T.case("a large title and heading show the state of a task", function()
  T.snacks()
  local asked = {}
  T.lettering({
    get = function(spec)
      asked[spec.text] = spec.fg
      return "/big/" .. #asked
    end,
  })
  require("org-present").setup({})
  vim.cmd.enew()
  vim.bo.filetype = "org"
  vim.api.nvim_buf_set_lines(0, 0, -1, false, {
    "* DONE Ship it",
    "** TODO Open one",
    "** DONE Closed one",
    "** CANCELLED Dropped one",
    "** Plain one",
  })
  require("org-present").start()
  local function fg(group)
    return vim.api.nvim_get_hl(0, { name = group, link = false }).fg
  end
  T.eq("the title leads with a mark", asked["✓ Ship it"] ~= nil, true)
  T.eq("a heading's mark and color are its state's", {
    asked["○ Open one"] == fg("OrgPresentBigTodo"),
    asked["✓ Closed one"] == fg("OrgPresentBigDone"),
    asked["✗ Dropped one"] == fg("OrgPresentBigOff"),
  }, { true, true, true })
  T.eq(
    "a heading that is no task has neither",
    asked["Plain one"] == fg("OrgPresentBigHeading"),
    true
  )
  press("q")
end)
