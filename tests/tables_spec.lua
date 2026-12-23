local T = require("helpers")

local ns = vim.api.nvim_create_namespace("org_present_tables")

local function marks()
  return vim.api.nvim_buf_get_extmarks(0, ns, 0, -1, { details = true })
end

-- The rows (1-based) that have something drawn on them.
local function drawn()
  local rows = {}
  for _, mark in ipairs(marks()) do
    if mark[4].virt_text then
      rows[mark[2] + 1] = true
    end
  end
  return rows
end

local function org(lines)
  vim.cmd.enew()
  vim.bo.filetype = "org"
  vim.api.nvim_buf_set_lines(0, 0, -1, false, lines)
end

T.case("tables of an Org buffer drawn as grids", function()
  local present = require("org-present")
  present.setup({})
  org({
    "text",
    "| a | b |",
    "|---+---|",
    "| c | d |",
    "more",
    "| e | f |",
    "#+begin_src org",
    "| in | code |",
    "#+end_src",
  })
  vim.api.nvim_win_set_cursor(0, { 1, 0 })
  present.tables("on")
  T.eq("both tables are drawn, row by row, the rule too", drawn(), {
    [2] = true,
    [3] = true,
    [4] = true,
    [6] = true,
  })
  T.eq("a table in a block is code: left as it is", drawn()[8], nil)
  T.eq("the buffer itself is not changed", vim.api.nvim_buf_get_lines(0, 1, 2, false), {
    "| a | b |",
  })
  T.eq("its text is hidden, which asks for 'conceallevel' 2", vim.wo.conceallevel, 2)
  vim.api.nvim_win_set_cursor(0, { 3, 0 })
  vim.api.nvim_exec_autocmds("CursorMoved", { buffer = 0 })
  T.eq("the table the cursor is in is text again, the other still drawn", drawn(), {
    [6] = true,
  })
  vim.api.nvim_win_set_cursor(0, { 5, 0 })
  vim.api.nvim_exec_autocmds("CursorMoved", { buffer = 0 })
  T.eq("and it is drawn once the cursor leaves", drawn(), {
    [2] = true,
    [3] = true,
    [4] = true,
    [6] = true,
  })
  vim.api.nvim_buf_set_lines(0, 5, 6, false, { "| edited | cell |" })
  vim.api.nvim_exec_autocmds("TextChanged", { buffer = 0 })
  local text = vim.inspect(marks()):find("edited", 1, true)
  T.eq("an edit is drawn", text ~= nil, true)
  present.tables("toggle")
  T.eq(
    "toggling again takes the grids off",
    { #marks(), require("org-present.screen.tables").is_attached() },
    {
      0,
      false,
    }
  )
  present.tables("toggle")
  T.eq("and on again", #marks() > 0, true)
  present.tables("off")
  vim.cmd.bwipeout({ bang = true })
end)

T.case("the tables option draws them in every Org buffer", function()
  require("org-present").setup({ tables = true })
  org({ "| a |" })
  vim.cmd("doautocmd FileType org")
  vim.api.nvim_win_set_cursor(0, { 1, 0 })
  vim.api.nvim_buf_set_lines(0, 0, -1, false, { "x", "| a |" })
  vim.api.nvim_exec_autocmds("TextChanged", { buffer = 0 })
  T.eq("a table is drawn without being asked", drawn(), { [2] = true })
  require("org-present").tables("off")
  require("org-present").setup({})
  vim.api.nvim_clear_autocmds({ group = "org_present_tables_ft" })
  vim.cmd.bwipeout({ bang = true })
end)

T.case("a slide's own buffer is not given the editing grids", function()
  require("org-present").setup({ tables = true })
  vim.cmd.enew()
  vim.bo.buftype = "nofile"
  vim.bo.filetype = "org"
  vim.api.nvim_buf_set_lines(0, 0, -1, false, { "x", "| a |" })
  T.eq(
    "a table drawn by the slide stays single",
    require("org-present.screen.tables").is_attached(),
    false
  )
  require("org-present").setup({})
  vim.api.nvim_clear_autocmds({ group = "org_present_tables_ft" })
  vim.cmd.bwipeout({ bang = true })
end)

T.case("a grid keeps to the indent another plugin puts before its rows", function()
  local present = require("org-present")
  present.setup({})
  org({ "* H", "| a | b |", "|---+---|", "| c | d |" })
  local other = vim.api.nvim_create_namespace("test_indent")
  for row = 0, 3 do
    vim.api.nvim_buf_set_extmark(0, other, row, 0, {
      virt_text = { { "  " } },
      virt_text_pos = "inline",
    })
  end
  vim.api.nvim_win_set_cursor(0, { 1, 0 })
  present.tables("on")
  local borders = {}
  for _, mark in ipairs(marks()) do
    for _, line in ipairs(mark[4].virt_lines or {}) do
      borders[#borders + 1] = line[1][1]
    end
  end
  T.eq("the borders start with the indent", borders, { "  ", "  " })
  present.tables("off")
  vim.cmd.bwipeout({ bang = true })
end)
