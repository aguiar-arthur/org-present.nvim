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

return T
