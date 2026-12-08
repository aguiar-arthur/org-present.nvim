local M = {}

local kinds = {
  ["*"] = "bold",
  ["/"] = "italic",
  ["_"] = "underline",
  ["="] = "verbatim",
  ["~"] = "code",
  ["+"] = "strikethrough",
}
local opens_after = "[%s%-%({'\"]"
local closes_before = "[%s%-%.,:;!%?'\"%)}%[]"

local function closing(line, mark, from)
  local e = line:find(mark, from, true)
  while e do
    local after = line:sub(e + 1, e + 1)
    if line:sub(e - 1, e - 1):match("%S") and (after == "" or after:match(closes_before)) then
      return e
    end
    e = line:find(mark, e + 1, true)
  end
end

function M.spans(line)
  local spans, s = {}, 1
  while s <= #line do
    local mark = line:sub(s, s)
    local next_char = line:sub(s + 1, s + 1)
    local e = kinds[mark]
      and (s == 1 or line:sub(s - 1, s - 1):match(opens_after))
      and next_char:match("%S")
      and next_char ~= mark
      and closing(line, mark, s + 2)
    if e then
      spans[#spans + 1] = { first = s, last = e, kind = kinds[mark] }
      s = e + 1
    else
      s = s + 1
    end
  end
  return spans
end

function M.plain(text)
  local out, from = {}, 1
  for _, span in ipairs(M.spans(text)) do
    out[#out + 1] = text:sub(from, span.first - 1)
    out[#out + 1] = text:sub(span.first + 1, span.last - 1)
    from = span.last + 1
  end
  out[#out + 1] = text:sub(from)
  return table.concat(out)
end

return M
