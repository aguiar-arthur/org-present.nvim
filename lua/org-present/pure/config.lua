---@alias OrgPresentAction "next"|"prev"|"first"|"last"|"next_block"|"prev_block"|"overview"|"notes"|"titles"|"run"|"clear"|"edit"|"help"|"quit"

---@class OrgPresentResult
---@field code integer exit code, 0 for success
---@field stdout? string
---@field stderr? string

---@alias OrgPresentRunner string[]|fun(code: string, ctx: { dir: string, lang: string, timeout?: integer }): OrgPresentResult?

---@class OrgPresentBlock
---@field buf integer the slide's buffer
---@field ns integer the namespace to draw in
---@field from integer first row of the block (its #+begin line), 1-based
---@field to integer last row of the block (its #+end line)
---@field lines string[] the slide's lines
---@field width integer columns the slide can use
---@field kind string `src`, `example`, `quote`, … lowercase
---@field lang string the language of a src block, or ""

---@class OrgPresentConfig
---@field width? integer columns of the slide window (default 100)
---@field margin? integer rows left free above and below the slide window (default 0)
---@field level? integer stars of a slide's headline (default 1)
---@field step_lists? boolean a step for each item of a list, as if a `#+PAUSE` followed it (default false)
---@field keys? table<OrgPresentAction, string[]> keys per action; each list replaces the default one
---@field highlights? table<string, vim.api.keyset.highlight> colors by group, `title` or `OrgPresentTitle`
---@field runners? table<string, OrgPresentRunner|false> how to run a src block, by language
---@field timeout? number seconds a code block may run (default 30)
---@field output? { namespaces?: string[] } other plugins' namespaces whose output is drawn in a panel
---@field blocks? table<string, fun(block: OrgPresentBlock): boolean?> draw a block kind or src language yourself; return true when drawn
---@field images? boolean show pictures with snacks.nvim's image module when the terminal can (default true)
---@field titles? "large"|"text" titles and headings drawn large as pictures where they show, or as text (default "large")
---@field title_font? string font file or fontconfig name for large titles (default "": fontconfig's monospace bold)
---@field math? boolean LaTeX formulas drawn as pictures where they show, or as text (default true)
---@field tables? boolean draw the tables of an Org buffer as grids while it is edited, but for the one under the cursor (default false)
---@field math_scale? number how much larger than the text formulas and diagrams are drawn (default 1)

local M = {}

---@type OrgPresentConfig
M.defaults = {
  width = 100,
  margin = 0,
  level = 1,
  step_lists = false,
  keys = {
    next = { "n", "l", "<Right>", "<Space>" },
    prev = { "p", "h", "<Left>", "<BS>" },
    first = { "gg" },
    last = { "G" },
    next_block = { "<Tab>" },
    prev_block = { "<S-Tab>" },
    overview = { "o" },
    notes = { "N" },
    titles = { "T" },
    run = { "r" },
    clear = { "R" },
    edit = { "e" },
    help = { "?" },
    quit = { "q", "<Esc>" },
  },
  highlights = {},
  runners = {},
  timeout = 30,
  output = { namespaces = { "sniprun" } },
  blocks = {},
  images = true,
  titles = "large",
  title_font = "",
  math = true,
  tables = false,
  math_scale = 1,
}

M.actions = {
  { "next", "Next step or slide" },
  { "prev", "Previous step or slide" },
  { "first", "First slide, or slide [count]" },
  { "last", "Last slide, or slide [count]" },
  { "next_block", "Next block on the slide" },
  { "prev_block", "Previous block on the slide" },
  { "overview", "Pick a slide by its title" },
  { "notes", "Show or hide the speaker notes" },
  { "titles", "Large titles or text" },
  { "run", "Run the code block under the cursor" },
  { "clear", "Clear the slide's code output" },
  { "edit", "Edit this slide" },
  { "help", "Show these keys" },
  { "quit", "End the presentation" },
}

local function list_of_strings(value)
  return vim.islist(value)
    and vim.iter(value):all(function(item)
      return type(item) == "string"
    end)
end

-- An option that is a number past zero, as a size or a scale must be.
local function above_zero(name, value)
  vim.validate(name, value, "number", true)
  if value ~= nil and not (value > 0 and value < math.huge) then
    error(("org-present: %s must be a number above 0, not %s"):format(name, value), 0)
  end
end

---@param opts? OrgPresentConfig
---@return OrgPresentConfig
function M.merge(opts)
  vim.validate("opts", opts, "table", true)
  opts = opts or {}
  for key in pairs(opts) do
    if M.defaults[key] == nil then
      error(("org-present: unknown option %q"):format(key), 0)
    end
  end
  above_zero("width", opts.width)
  vim.validate("margin", opts.margin, "number", true)
  vim.validate("level", opts.level, "number", true)
  vim.validate("step_lists", opts.step_lists, "boolean", true)
  vim.validate("keys", opts.keys, "table", true)
  vim.validate("highlights", opts.highlights, "table", true)
  vim.validate("runners", opts.runners, "table", true)
  above_zero("timeout", opts.timeout)
  vim.validate("output", opts.output, "table", true)
  vim.validate("blocks", opts.blocks, "table", true)
  vim.validate("images", opts.images, "boolean", true)
  vim.validate("title_font", opts.title_font, "string", true)
  vim.validate("math", opts.math, "boolean", true)
  vim.validate("tables", opts.tables, "boolean", true)
  above_zero("math_scale", opts.math_scale)
  if opts.titles ~= nil and opts.titles ~= "large" and opts.titles ~= "text" then
    error(
      ('org-present: titles must be "large" or "text", not %q'):format(tostring(opts.titles)),
      0
    )
  end
  for action, keys in pairs(opts.keys or {}) do
    if not M.defaults.keys[action] then
      error(("org-present: unknown action %q in keys"):format(action), 0)
    end
    if not list_of_strings(keys) then
      error(("org-present: keys.%s must be a list of keys"):format(action), 0)
    end
  end
  for lang, runner in pairs(opts.runners or {}) do
    if not (runner == false or type(runner) == "function" or list_of_strings(runner)) then
      error(("org-present: runners.%s must be a command list, a function or false"):format(lang), 0)
    end
  end
  local config = vim.tbl_extend("force", vim.deepcopy(M.defaults), opts)
  config.keys = vim.tbl_extend("force", M.defaults.keys, opts.keys or {})
  config.output = vim.tbl_extend("force", M.defaults.output, opts.output or {})
  return config
end

return M
