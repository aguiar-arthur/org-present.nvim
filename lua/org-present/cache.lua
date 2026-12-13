-- The folder pictures are kept in, and the queue that makes them: titles,
-- formulas and diagrams all wait here for their turn.

local M = {}

---@alias OrgPresentPriority "now"|"later" now: a slide waits for it; later: made ahead of time

-- What waits to be made. A picture a slide asks for now goes before the
-- ones made ahead of time, which wait their turn. A job is { path, work,
-- callbacks }; the one for a path, queued or running, is in `jobs`.
local queue = { now = {}, later = {} }
local jobs, running, failed = {}, 0, {}

-- How many pictures are made at once: LaTeX and ImageMagick each take a
-- core, so one is left to the editor.
M.limit = math.max(1, math.min(4, vim.uv.available_parallelism() - 1))

---@return string the folder pictures are kept in
function M.dir()
  return vim.fs.joinpath(vim.fn.stdpath("cache"), "org-present")
end

-- Forgets every picture, which ones failed and what waits to be made, so
-- that a new ImageMagick is tried again. A picture being made goes on, and
-- finds it is not wanted any more.
---@return integer pictures removed
function M.clear()
  local dir = M.dir()
  local count = #vim.fn.glob(vim.fs.joinpath(dir, "*.png"), false, true)
  vim.fn.delete(dir, "rf")
  queue, jobs, failed = { now = {}, later = {} }, {}, {}
  return count
end

---@return integer pictures being made or waiting to be
function M.pending()
  return running + #queue.now + #queue.later
end

-- Drops what was queued to be made ahead of time and has not started: a
-- new look (colors, size) asks for its own.
function M.forget_later()
  for _, job in ipairs(queue.later) do
    jobs[job.path] = nil
  end
  queue.later = {}
end

local pump

local function start(job)
  running = running + 1
  local tmp = job.path .. ".tmp.png"
  local over = false
  local function finish(ok)
    if over then
      return
    end
    over = true
    ok = ok and vim.uv.fs_rename(tmp, job.path) or false
    vim.schedule(function()
      running = running - 1
      -- Not the job for this path any more: the cache was cleared meanwhile.
      if jobs[job.path] == job then
        jobs[job.path] = nil
        failed[job.path] = not ok or nil
      else
        ok = false
      end
      for _, done in ipairs(job.callbacks) do
        done(ok and job.path or nil)
      end
      pump()
    end)
  end
  vim.fn.mkdir(vim.fs.dirname(job.path), "p")
  if not pcall(job.work, tmp, finish) then
    finish(false)
  end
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
  local job = jobs[path]
  if job then
    job.callbacks[#job.callbacks + 1] = done
    if priority ~= "later" then
      for i, queued in ipairs(queue.later) do
        if queued == job then
          queue.now[#queue.now + 1] = table.remove(queue.later, i)
          break
        end
      end
    end
    return nil
  end
  job = { path = path, work = work, callbacks = { done } }
  jobs[path] = job
  table.insert(queue[priority or "now"], job)
  pump()
  return nil
end

return M
