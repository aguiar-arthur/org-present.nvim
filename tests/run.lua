local root = vim.fn.fnamemodify(debug.getinfo(1, "S").source:sub(2), ":p:h:h")
vim.opt.rtp:prepend(root)
vim.cmd.runtime("plugin/org-present.lua")
package.path = root .. "/tests/?.lua;" .. package.path

local T = require("helpers")
for _, file in ipairs(vim.fn.glob(root .. "/tests/*_spec.lua", false, true)) do
  dofile(file)
end

if #T.failed > 0 then
  io.stderr:write(table.concat(T.failed, "\n") .. "\n")
  io.stderr:write(("%d cases, %d failures\n"):format(T.cases, #T.failed))
  os.exit(1)
end
io.stdout:write(("%d cases, all passed\n"):format(T.cases))
os.exit(0)
