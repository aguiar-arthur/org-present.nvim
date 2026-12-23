-- What a row of text shows in place of its markup: emphasis, links and symbols.

local markup = require("org-present.pure.markup")

local M = {}

-- The part of a link that does not show: its target and brackets.
local function hidden_in(links, pos)
  for _, link in ipairs(links) do
    if pos >= link.first and pos <= link.last and (pos < link.shown or pos > link.shown_last) then
      return true
    end
  end
  return false
end

local function links(canvas, i)
  for _, link in ipairs(markup.links(canvas.lines[i])) do
    canvas:hide(i, link.first - 1, link.shown - 1)
    canvas:hide(i, link.shown_last, link.last)
    canvas:mark(i, link.shown - 1, { end_col = link.shown_last, hl_group = "OrgPresentLink" })
  end
end

-- Entities and scripts, drawn as the symbols they stand for. Code and verbatim
-- text is left as it was written.
local function symbols(canvas, i)
  local line = canvas.lines[i]
  local skip = markup.links(line)
  for _, span in ipairs(markup.spans(line)) do
    if span.kind == "code" or span.kind == "verbatim" then
      skip[#skip + 1] =
        { first = span.first, last = span.last, shown = span.last + 1, shown_last = 0 }
    end
  end
  for _, symbol in ipairs(markup.symbols(line)) do
    if not (hidden_in(skip, symbol.first) or hidden_in(skip, symbol.last)) then
      canvas:hide(i, symbol.first - 1, symbol.last)
      if symbol.text ~= "" then
        canvas:mark(i, symbol.first - 1, {
          virt_text = { { symbol.text } },
          virt_text_pos = "inline",
        })
      end
    end
  end
end

local function emphasis(canvas, i)
  local hidden = markup.links(canvas.lines[i])
  for _, span in ipairs(markup.spans(canvas.lines[i])) do
    if not (hidden_in(hidden, span.first) or hidden_in(hidden, span.last)) then
      canvas:hide(i, span.first - 1, span.first)
      canvas:hide(i, span.last - 1, span.last)
      canvas:mark(i, span.first, { end_col = span.last - 1, hl_group = "@org." .. span.kind })
    end
  end
end

-- What a row of text shows in place of its markup: emphasis, links and symbols.
function M.markup(canvas, i)
  emphasis(canvas, i)
  links(canvas, i)
  symbols(canvas, i)
end

return M
