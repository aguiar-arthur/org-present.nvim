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

---@class OrgPresentLink
---@field first integer byte of the first `[`
---@field last integer byte of the last `]`
---@field shown integer byte where the text that shows begins
---@field shown_last integer byte where it ends

-- The links of a line, `[[target][description]]` and `[[target]]`: what shows
-- is the description, or the target when there is none.
---@param line string
---@return OrgPresentLink[]
function M.links(line)
  local out, init = {}, 1
  while true do
    local s = line:find("[[", init, true)
    if not s then
      return out
    end
    local target, desc, after = line:match("^%[%[([^%]]+)%]%[([^%]]+)%]%]()", s)
    if target then
      out[#out + 1] = {
        first = s,
        last = after - 1,
        shown = s + 2 + #target + 2,
        shown_last = after - 3,
      }
      init = after
    else
      target, after = line:match("^%[%[([^%]]+)%]%]()", s)
      if target then
        out[#out + 1] = { first = s, last = after - 1, shown = s + 2, shown_last = after - 3 }
        init = after
      else
        init = s + 2
      end
    end
  end
end

-- The line as it reads once links show only their text.
---@param line string
---@return string
function M.unlink(line)
  local out, from = {}, 1
  for _, link in ipairs(M.links(line)) do
    out[#out + 1] = line:sub(from, link.first - 1)
    out[#out + 1] = line:sub(link.shown, link.shown_last)
    from = link.last + 1
  end
  out[#out + 1] = line:sub(from)
  return table.concat(out)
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
