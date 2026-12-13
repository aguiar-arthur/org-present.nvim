-- The folder pictures are kept in, and the queue that makes them: titles,
-- formulas and diagrams all wait here for their turn.

local M = {}

---@alias OrgPresentPriority "now"|"later" now: a slide waits for it; later: made ahead of time

-- What waits to be made. A picture a slide asks for now goes before the
-- ones made ahead of time, which wait their turn.
local queue = { now = {}, later = {} }
local running, callbacks, failed = 0, {}, {}

-- How many pictures are made at once: LaTeX and ImageMagick each take a
-- core, so one is left to the editor.
M.limit = math.max(1, math.min(4, vim.uv.available_parallelism() - 1))

---@return string the folder pictures are kept in
function M.dir()
  return vim.fs.joinpath(vim.fn.stdpath("cache"), "org-present")
end

-- Forgets every picture, and which ones failed, so that a new ImageMagick
-- is tried again.
---@return integer pictures removed
function M.clear()
  local dir = M.dir()
  local count = #vim.fn.glob(vim.fs.joinpath(dir, "*.png"), false, true)
  vim.fn.delete(dir, "rf")
  failed = {}
  return count
end

---@return integer pictures being made or waiting to be
function M.pending()
  return running + #queue.now + #queue.later
end

local pump

local function start(job)
  running = running + 1
  local tmp = job.path .. ".tmp.png"
  vim.fn.mkdir(vim.fs.dirname(job.path), "p")
  job.work(tmp, function(ok)
    ok = ok and vim.uv.fs_rename(tmp, job.path) or false
    vim.schedule(function()
      running = running - 1
      failed[job.path] = not ok or nil
      local told = callbacks[job.path] or {}
      callbacks[job.path] = nil
      for _, done in ipairs(told) do
        done(ok and job.path or nil)
      end
      pump()
    end)
  end)
end

function pump()
  while running < M.limit do
    local job = table.remove(queue.now, 1) or table.remove(queue.later, 1)
    if not job then
      return
    end
    start(job)
  end
end

-- Pictures are made a few at a time, each once: a slide asks again for one
-- on its way rather than starting it twice. One asked for now that is
-- waiting among those made ahead of time moves up to the front.
---@param path string where the picture is kept
---@param work fun(tmp: string, finish: fun(ok: boolean)) makes the picture at tmp
---@param done? fun(path?: string) called once the picture is made, or failed (nil)
---@param priority? OrgPresentPriority default "now"
---@return string? the picture, if it is made already
function M.request(path, work, done, priority)
  if vim.uv.fs_stat(path) then
    return path
  end
  if failed[path] then
    return nil
  end
  if callbacks[path] then
    callbacks[path][#callbacks[path] + 1] = done
    if priority ~= "later" then
      for i, job in ipairs(queue.later) do
        if job.path == path then
          queue.now[#queue.now + 1] = table.remove(queue.later, i)
          break
        end
      end
    end
    return nil
  end
  callbacks[path] = { done }
  table.insert(queue[priority or "now"], { work = work, path = path })
  pump()
  return nil
end

return M
