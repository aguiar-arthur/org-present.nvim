local T = { failed = {}, cases = 0 }

local stubs = {}

function T.eq(name, got, want)
  if not vim.deep_equal(got, want) then
    T.failed[#T.failed + 1] = ("%s: wanted %s, got %s"):format(
      name,
      vim.inspect(want),
      vim.inspect(got)
    )
  end
end

function T.stub(tbl, key, value)
  stubs[#stubs + 1] = { tbl = tbl, key = key, value = tbl[key] }
  tbl[key] = value
end

local function restore()
  for i = #stubs, 1, -1 do
    stubs[i].tbl[stubs[i].key] = stubs[i].value
    stubs[i] = nil
  end
end

function T.case(name, fn)
  T.cases = T.cases + 1
  local ok, err = xpcall(fn, debug.traceback)
  restore()
  if not ok then
    T.failed[#T.failed + 1] = ("%s: crashed: %s"):format(name, tostring(err))
  end
end

function T.press(keys)
  vim.api.nvim_feedkeys(vim.keycode(keys), "x", false)
end

-- A new buffer holding a deck, as the current one.
function T.deck(lines)
  vim.cmd.enew()
  vim.bo.filetype = "org"
  vim.api.nvim_buf_set_lines(0, 0, -1, false, lines)
end

function T.footer()
  local chunks = vim.api.nvim_win_get_config(0).footer or {}
  return table.concat(vim.tbl_map(function(chunk)
    return chunk[1]
  end, chunks))
end

function T.count()
  return T.footer():match("%d+ / %d+")
end

function T.titled(title)
  return #vim.tbl_filter(function(win)
    return vim.inspect(vim.api.nvim_win_get_config(win).title or ""):find(title, 1, true) ~= nil
  end, vim.api.nvim_list_wins())
end

-- What is drawn under the code blocks of the slide.
function T.output()
  local ns = vim.api.nvim_create_namespace("org_present")
  return vim.inspect(vim.tbl_map(function(mark)
    return mark[4].virt_lines
  end, vim.api.nvim_buf_get_extmarks(0, ns, 0, -1, { details = true })))
end

-- A snacks.nvim that shows nothing and remembers what it was asked to place.
---@param opts? { rows?: integer, drawn?: fun(file: string) }
---@return { file: string, opts: table }[] placed
function T.snacks(opts)
  opts = opts or {}
  local placed = {}
  T.stub(package.loaded, "snacks", {
    image = {
      supports = function()
        return true
      end,
      image = { new = function() end },
      placement = {
        new = function(_, file, o)
          placed[#placed + 1] = { file = file, opts = o }
          return { file = file }
        end,
        update = function(picture)
          if opts.drawn then
            opts.drawn(picture.file)
          end
        end,
        clean = function() end,
      },
      util = {
        fit = function()
          return { width = 10, height = opts.rows or 3 }
        end,
      },
    },
  })
  return placed
end

-- Large titles without ImageMagick or a font: every one is made already,
-- unless `over` says otherwise.
---@param over? { ready?: function, get?: function }
function T.lettering(over)
  over = over or {}
  local inscribe = require("org-present.machine.inscribe")
  local images = require("org-present.machine.images")
  T.stub(images, "ready", over.ready or function()
    return true
  end)
  T.stub(images, "cell", function()
    return { width = 16, height = 36, scale = 2 }
  end)
  T.stub(inscribe, "font", function()
    return "/fonts/Mono.ttf"
  end)
  T.stub(inscribe, "get", over.get or function(spec)
    return "/big/" .. spec.text
  end)
end

return T
