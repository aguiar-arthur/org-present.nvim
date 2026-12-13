local T = require("helpers")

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

-- A job that never finishes would hold one of the few places for good.
T.case("the queue keeps going when a job goes wrong", function()
  local cache = require("org-present.cache")
  local dir = vim.fn.tempname()
  vim.fn.mkdir(dir, "p")
  vim.wait(5000, function()
    return cache.pending() == 0
  end)
  T.stub(cache, "limit", 1)
  local function path(name)
    return vim.fs.joinpath(dir, name .. ".png")
  end
  local told = {}
  local function said(name)
    return function(made)
      told[name] = made or false
    end
  end
  cache.request(path("throws"), function()
    error("no such program")
  end, said("throws"))
  T.eq("a job that raises is reported as failed", told.throws == nil, true)
  vim.wait(1000, function()
    return told.throws ~= nil
  end)
  T.eq("and said so", told.throws, false)
  T.eq("and does not stay counted", cache.pending(), 0)

  local twice
  cache.request(path("twice"), function(tmp, finish)
    twice = function(ok)
      vim.fn.writefile({ "png" }, tmp)
      finish(ok)
    end
  end)
  twice(true)
  twice(true)
  vim.wait(1000, function()
    return cache.pending() == 0
  end)
  local started, finishes = {}, {}
  for _, name in ipairs({ "one", "two" }) do
    cache.request(path(name), function(_, finish)
      started[#started + 1] = name
      finishes[name] = finish
    end)
  end
  T.eq("a job that finishes twice does not widen the limit", started, { "one" })
  finishes.one(false)
  vim.wait(1000, function()
    return finishes.two ~= nil
  end)
  finishes.two(false)
  vim.wait(1000, function()
    return cache.pending() == 0
  end)
end)

T.case("clearing the cache while pictures are being made", function()
  local cache = require("org-present.cache")
  local dir = vim.fn.tempname()
  T.stub(vim.fn, "stdpath", function()
    return dir
  end)
  vim.wait(5000, function()
    return cache.pending() == 0
  end)
  T.stub(cache, "limit", 2)
  local path = vim.fs.joinpath(cache.dir(), "p.png")
  local old, new = {}, {}
  local finish_old
  cache.request(path, function(_, finish)
    finish_old = finish
  end, function(made)
    old[#old + 1] = made or false
  end)
  cache.clear()
  local finish_new
  cache.request(path, function(tmp, finish)
    finish_new = function()
      vim.fn.writefile({ "png" }, tmp)
      finish(true)
    end
  end, function(made)
    new[#new + 1] = made or false
  end)
  T.eq(
    "a request after the clear is made afresh, not joined to the old one",
    finish_new ~= nil,
    true
  )
  finish_old(false)
  finish_new()
  vim.wait(1000, function()
    return #new > 0 and #old > 0
  end)
  T.eq("each is told its own: the old one failed, the new one made", { old, new }, {
    { false },
    { path },
  })
  T.eq("and the picture is not remembered as failed", cache.request(path, function() end), path)
end)

T.case("pictures made ahead of time can be forgotten", function()
  local cache = require("org-present.cache")
  vim.wait(5000, function()
    return cache.pending() == 0
  end)
  T.stub(cache, "limit", 0)
  local dir = vim.fn.tempname()
  vim.fn.mkdir(dir, "p")
  local function path(name)
    return vim.fs.joinpath(dir, name .. ".png")
  end
  local started = {}
  local function work(name)
    return function()
      started[#started + 1] = name
    end
  end
  cache.request(path("later"), work("later"), nil, "later")
  cache.request(path("now"), work("now"))
  T.eq("both wait", cache.pending(), 2)
  cache.forget_later()
  T.eq("the one a slide waits for stays", cache.pending(), 1)
  cache.request(path("later"), work("later again"), nil, "later")
  T.eq("and a forgotten one can be asked for again", cache.pending(), 2)
  cache.clear()
end)
