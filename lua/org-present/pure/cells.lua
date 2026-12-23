-- How wide text is on the screen: columns, not bytes.

local M = {}

---@return integer columns a text takes
function M.cells(text)
  return vim.fn.strdisplaywidth(text)
end

function M.pad(n)
  return string.rep(" ", math.max(0, n))
end

function M.cut(text, limit)
  local used, byte = 0, 0
  for char in text:gmatch("[%z\1-\127\194-\244][\128-\191]*") do
    used = used + M.cells(char)
    if used > limit then
      return byte
    end
    byte = byte + #char
  end
  return #text
end

return M
