local T = require("helpers")
local press = T.press

T.case("pictures in the middle of the slide", function()
  local dir = vim.fn.tempname()
  vim.fn.mkdir(dir, "p")
  vim.fn.writefile({ "" }, dir .. "/pic.png")
  local placements = T.snacks({ rows = 4 })
  -- the options of the picture placed last
  local placed = setmetatable({}, {
    __index = function(_, key)
      return placements[#placements].opts[key]
    end,
  })
  vim.cmd.enew()
  vim.bo.filetype = "org"
  vim.api.nvim_buf_set_lines(0, 0, -1, false, {
    "* Picture",
    "[[file:" .. dir .. "/pic.png]]",
    "* With text",
    "Before",
    "[[file:" .. dir .. "/pic.png]]",
    "* Missing",
    "[[file:" .. dir .. "/gone.png]]",
  })
  require("org-present").start()
  local buf = vim.api.nvim_get_current_buf()
  local width = vim.api.nvim_win_get_width(0) - 4
  local row = placed.pos[1]
  local col = math.floor((width - 10) / 2)
  placed.on_update_pre({ img = { file = dir .. "/pic.png" }, opts = placements[#placements].opts })
  T.eq("a picture is laid out from the column that centers it", {
    placed.pos,
    placed.range,
    vim.api.nvim_buf_get_lines(buf, row - 1, row, false)[1],
  }, { { row, col }, { row, col, row, col + 1 }, string.rep(" ", col + 1) })
  local lift = vim.api.nvim_create_namespace("org_present_picture")
  local function lifted()
    local marks = vim.api.nvim_buf_get_extmarks(buf, lift, 0, -1, { details = true })
    return marks[1] and #marks[1][4].virt_lines or 0
  end
  local above = vim.api.nvim_win_text_height(0, { end_row = row - 2 }).all
  T.eq(
    "a picture alone on its slide sits in the middle of the room below the title",
    lifted(),
    math.floor((vim.api.nvim_win_get_height(0) - above - 4) / 2)
  )

  press("n")
  placed.on_update_pre({ img = { file = dir .. "/pic.png" }, opts = placements[#placements].opts })
  T.eq("a picture with text around it stays where it is", lifted(), 0)

  press("n")
  local ns = vim.api.nvim_create_namespace("org_present")
  local label
  for _, mark in ipairs(vim.api.nvim_buf_get_extmarks(0, ns, 0, -1, { details = true })) do
    local chunks = mark[4].virt_text or {}
    if chunks[2] and chunks[2][1]:find("gone.png", 1, true) then
      label = chunks
    end
  end
  T.eq(
    "a picture that cannot be shown leaves its label in the middle",
    #label[1][1],
    math.floor((width - vim.fn.strdisplaywidth(label[2][1])) / 2)
  )
  press("q")
end)

T.case("a ready picture is drawn at once", function()
  local drawn = {}
  T.snacks({
    drawn = function(file)
      drawn[#drawn + 1] = file
    end,
  })
  T.lettering()
  require("org-present").setup({})
  vim.cmd.enew()
  vim.bo.filetype = "org"
  vim.api.nvim_buf_set_lines(0, 0, -1, false, { "* Why", "one", "#+PAUSE", "two" })
  require("org-present").start()
  drawn = {}
  press("n")
  T.eq("a step draws the title before it returns", drawn, { "/big/Why" })
  press("q")
end)
