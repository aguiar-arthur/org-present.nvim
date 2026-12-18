-- Pictures on a slide, which snacks.nvim places: where they go, when they
-- are drawn, and the label of one that cannot be shown.

local draw = require("org-present.pure.draw")

local M = {}

local ns = vim.api.nvim_create_namespace("org_present")
local lift = vim.api.nvim_create_namespace("org_present_picture")

-- snacks.nvim draws a picture from the column its link starts at, and knows
-- the picture's size only once it has loaded it. Just before it lays the
-- picture out, the link's line becomes blank up to the column that centers
-- the picture, followed by one cell for snacks to hide. A picture alone on
-- its slide also gets blank rows above it, to sit in the middle of the room
-- below the title. `known` is told how many rows the picture takes, which a
-- slide that has to be paged cannot know before the picture is loaded.
---@param known? fun(rows: integer)
function M.center(buf, row, width, win, alone, left, known)
  return function(placement)
    local snacks = require("snacks")
    local ok, size = pcall(snacks.image.util.fit, placement.img.file, {
      width = placement.opts.max_width,
      height = placement.opts.max_height,
    }, { info = placement.img.info })
    if not ok or not vim.api.nvim_buf_is_valid(buf) then
      return
    end
    if known then
      known(size.height)
    end
    local col = left and 0 or draw.indent(size.width, width)
    local line = string.rep(" ", col + 1)
    if vim.api.nvim_buf_get_lines(buf, row - 1, row, false)[1] ~= line then
      vim.bo[buf].modifiable = true
      vim.api.nvim_buf_set_lines(buf, row - 1, row, false, { line })
      vim.bo[buf].modifiable = false
    end
    placement.opts.pos = { row, col }
    placement.opts.range = { row, col, row, col + 1 }
    vim.api.nvim_buf_clear_namespace(buf, lift, 0, -1)
    if alone and row > 1 and vim.api.nvim_win_is_valid(win) then
      local above = vim.api.nvim_win_text_height(win, { end_row = row - 2 }).all
      local rows = draw.indent(size.height, vim.api.nvim_win_get_height(win) - above)
      if rows > 0 then
        local blank = {}
        for i = 1, rows do
          blank[i] = { { "" } }
        end
        vim.api.nvim_buf_set_extmark(buf, lift, row - 1, 0, {
          virt_lines = blank,
          virt_lines_above = true,
        })
      end
    end
  end
end

-- snacks.nvim draws a new picture on a later turn of the event loop. Until
-- then the rows it takes are missing and everything under it jumps up, on
-- every step, so a picture that is ready is drawn at once.
function M.place(buf, path, opts)
  local placement = require("snacks").image.placement
  local picture = placement.new(buf, path, opts)
  if picture and placement.update then
    placement.update(picture)
  end
end

---@param enabled boolean whether pictures are asked for at all
---@param known? fun(rows: integer) told how many rows the picture takes
function M.show(buf, image, width, win, alone, enabled, known)
  local name = vim.fn.fnamemodify(image.path, ":t")
  local ok, snacks = pcall(require, "snacks")
  if not vim.uv.fs_stat(image.path) then
    name = name .. " (not found)"
  elseif enabled and ok and snacks.image and snacks.image.supports(image.path) then
    M.place(buf, image.path, {
      pos = { image.row, 0 },
      range = { image.row, 0, image.row, image.width },
      conceal = true,
      inline = true,
      max_width = width,
      max_height = math.floor(vim.api.nvim_win_get_height(win) * 0.6),
      on_update_pre = M.center(buf, image.row, width, win, alone, nil, known),
    })
    return
  end
  local label = " ▣ " .. name .. " "
  vim.api.nvim_buf_set_extmark(buf, ns, image.row - 1, 0, {
    virt_text = {
      { string.rep(" ", draw.indent(vim.fn.strdisplaywidth(label), width)) },
      { label, "OrgPresentLabel" },
    },
    virt_text_pos = "inline",
    priority = 150,
  })
end

-- Have snacks.nvim load a picture before its slide is shown: one it has not
-- seen is drawn a moment late, and the slide jumps as it arrives.
function M.load(path)
  if path then
    pcall(function()
      require("snacks").image.image.new(path)
    end)
  end
end

---Takes every picture off a buffer, and the rows that held one in place.
function M.clean(buf)
  local ok, snacks = pcall(require, "snacks")
  if ok and snacks.image then
    snacks.image.placement.clean(buf)
  end
  vim.api.nvim_buf_clear_namespace(buf, lift, 0, -1)
end

return M
