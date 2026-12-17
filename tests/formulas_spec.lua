local T = require("helpers")
local press = T.press

local function math_deck(lines, opts, ready, row)
  local placements = T.snacks()
  local typeset = require("org-present.machine.typeset")
  T.stub(typeset, "ready", function()
    return ready
  end)
  T.stub(require("org-present.machine.images"), "cell", function()
    return { width = 16, height = 36, scale = 2 }
  end)
  local specs = {}
  T.stub(typeset, "get", function(spec)
    specs[#specs + 1] = spec
    if not spec.tex:find("broken", 1, true) then
      return "/math/" .. spec.tex
    end
  end)
  T.stub(typeset, "size", function(path)
    return path:find("int", 1, true) and { width = 160, height = 108 }
      or { width = 96, height = 36 }
  end)
  require("org-present").setup(opts or {})
  vim.cmd.enew()
  vim.bo.filetype = "org"
  vim.api.nvim_buf_set_lines(0, 0, -1, false, lines)
  if row then
    vim.api.nvim_win_set_cursor(0, { row, 0 })
  end
  require("org-present").start({ titles = "text" })
  local text = vim.api.nvim_buf_get_lines(0, 0, -1, false)
  local labels = {}
  for _, mark in ipairs(vim.api.nvim_buf_get_extmarks(0, -1, 0, -1, { details = true })) do
    for _, chunk in ipairs(mark[4].virt_text or {}) do
      if chunk[2] == "OrgPresentLabel" then
        labels[#labels + 1] = vim.trim(chunk[1])
      end
    end
  end
  press("q")
  require("org-present").setup({})
  local placed = vim.tbl_map(function(p)
    local o = p.opts
    return { file = p.file, range = o.range, w = o.max_width, h = o.max_height }
  end, placements)
  return placed, text, labels, specs
end

T.case("formulas as pictures", function()
  local placed, text = math_deck({
    "* Math",
    "Energy $E = mc^2$ here.",
    "\\[ \\int x \\]",
    "#+begin_src lua",
    "print('$a$')",
    "#+end_src",
  }, {}, true)
  T.eq(
    "a formula in a line and one on its own rows are pictures",
    vim.tbl_map(function(p)
      return p.file
    end, placed),
    { "/math/E = mc^2", "/math/\\int x" }
  )
  local row = vim.iter(text):find(function(line)
    return line:find("^Energy")
  end)
  T.eq(
    "the one in the line takes the picture's six cells, as a word would",
    vim.fn.strdisplaywidth(row),
    #"Energy " + 6 + #" here."
  )
  T.eq("and its picture is one row, over those cells", {
    placed[1].h,
    placed[1].range[4] - placed[1].range[2],
    placed[1].w,
  }, { 1, 4 * 6, 4 })
  T.eq("the display one is as many rows as it needs", placed[2].h, 3)
  T.eq("a formula in code stays code", vim.tbl_contains(text, "print('$a$')"), true)
end)

T.case("formulas drawn larger", function()
  local _, _, _, specs = math_deck(
    { "* Math", "Energy $E$ and", "\\[ \\int x \\]" },
    { math_scale = 1.5 },
    true
  )
  T.eq("every formula is asked for", #specs >= 2, true)
  T.eq(
    "the scale reaches every display formula",
    vim
      .iter(specs)
      :filter(function(spec)
        return spec.display
      end)
      :all(function(spec)
        return spec.scale == 1.5
      end),
    true
  )
  T.eq(
    "and a formula in a line keeps the text's size",
    vim
      .iter(specs)
      :filter(function(spec)
        return not spec.display
      end)
      :all(function(spec)
        return spec.scale == nil
      end),
    true
  )
end)

T.case("air around a formula on its own rows", function()
  local function gap(lines)
    local _, text = math_deck(lines, {}, true)
    local first, last
    for i, line in ipairs(text) do
      first = line == "before" and i or first
      last = line == "after" and i or last
    end
    return last - first
  end
  T.eq(
    "text touching it above and below is set apart by a row each",
    gap({
      "* Math",
      "before",
      "\\[ \\int x \\]",
      "after",
    }),
    4
  )
  T.eq(
    "and a blank row already there is left alone",
    gap({
      "* Math",
      "before",
      "",
      "\\[ \\int x \\]",
      "",
      "after",
    }),
    4
  )
end)

T.case("formulas made ahead of time", function()
  local _, _, _, specs = math_deck({
    "* A",
    "has $a$",
    "* B",
    "has $b$",
    "* C",
    "has $c$",
  }, {}, true, 3)
  T.eq("the slide shown asks for its formula to be made now", {
    specs[1].tex,
    specs[1].priority,
  }, { "b", nil })
  local ahead = vim.tbl_map(
    function(spec)
      return spec.tex
    end,
    vim.tbl_filter(function(spec)
      return spec.priority == "later"
    end, specs)
  )
  T.eq("the others are made in the background, from that slide on", ahead, { "b", "c", "a" })
end)

T.case("formulas as text", function()
  local lines = { "* Math", "Energy $E = mc^2$ here.", "\\[ \\int x \\]" }
  local placed, text, labels = math_deck(lines, {}, false)
  T.eq("where pictures cannot be, none is made", #placed, 0)
  T.eq("a formula in a line is text", vim.tbl_contains(text, "Energy E = mc² here."), true)
  T.eq(
    "a display one is a math panel with its source",
    vim.list_contains(labels, "math") and vim.list_contains(text, "\\int x"),
    true
  )
  placed = math_deck(lines, { math = false }, true)
  T.eq("math = false keeps them text", #placed, 0)
  placed = math_deck(vim.list_extend({ "#+STARTUP: nolatexpreview" }, lines), {}, true)
  T.eq("and so does #+STARTUP: nolatexpreview", #placed, 0)
  placed = math_deck(vim.list_extend({ "#+STARTUP: latexpreview" }, lines), { math = false }, true)
  T.eq("#+STARTUP: latexpreview draws them over math = false", #placed, 2)
end)

T.case("a diagram on a slide", function()
  local lines = {
    "#+LATEX_HEADER: \\usetikzlibrary{calc}",
    "* Flow",
    "\\begin{tikzpicture}",
    "  \\draw (0,0) -- (1,1);",
    "\\end{tikzpicture}",
  }
  local typeset = require("org-present.machine.typeset")
  local asked
  T.stub(typeset, "path", function(spec)
    asked = spec
    return "/diagram"
  end)
  local placed = math_deck(lines, {}, true)
  T.eq("it is a picture over its stand-in", #placed, 1)
  local _, text, labels = math_deck(lines, {}, false)
  T.eq("without LaTeX or pictures it is a diagram panel with its source", {
    vim.list_contains(labels, "diagram"),
    vim.list_contains(text, "  \\draw (0,0) -- (1,1);"),
  }, { true, true })
  T.stub(typeset, "failure", function()
    return "! Undefined control sequence."
  end)
  lines[4] = "  \\broken"
  local made, panel = math_deck(lines, {}, true)
  T.eq("one LaTeX cannot draw is its source, under what LaTeX said", {
    #made,
    vim.list_contains(panel, "! Undefined control sequence."),
    vim.list_contains(panel, "  \\broken"),
  }, { 0, true, true })
end)
