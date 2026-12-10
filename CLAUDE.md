# CLAUDE.md

Guide for Claude Code (and humans) working on org-present.nvim: a Neovim plugin, in Lua, that
presents an Org file as slides in a floating window. Title bands, code that runs on the slide,
steps (`#+PAUSE`), speaker notes (`:NOTES:` drawer), pictures, and colors taken from the user's
color scheme. It parses the `.org` text itself; nvim-orgmode and snacks.nvim are optional.

## Read first

| Doc | When |
|---|---|
| [README.md](README.md) | What users see: install, features, pictures, configure, FAQ |
| [doc/org-present.txt](doc/org-present.txt) | The reference: keys, slide syntax, runners, setup, colors, events |
| `lua/org-present/config.lua` | The option types (`OrgPresentConfig`) and defaults |

## Commands

```sh
make test   # nvim --headless --clean -l tests/run.lua; prints "N cases, all passed"
make lint   # stylua --check .
stylua .    # format
```

## Map

```text
plugin/org-present.lua      defines :OrgPresent; nothing else runs at startup
lua/org-present/init.lua    setup(), start(), state of the open deck, keys, render, events
lua/org-present/config.lua  option types, defaults, actions, merge() with validation
lua/org-present/slides.lua  parse an Org buffer into slides: title, body, steps, notes
lua/org-present/draw.lua    pure layout: wrap, bands, footer, blocks, tables, decorations
lua/org-present/markup.lua  Org emphasis spans (*bold*, /italic/, =verbatim=, …)
lua/org-present/run.lua     built-in runners per language, run a src block with a timeout
lua/org-present/colors.lua  highlight groups derived from the color scheme
lua/org-present/cursor.lua  hides the cursor on a slide until the presenter moves it
lua/org-present/lettering.lua  large titles: text drawn by magick into a cached picture; the
                            queue that makes every cached picture
lua/org-present/latex.lua   LaTeX math: find formulas, draw them (LaTeX, then magick), or text
lua/org-present/window.lua  floating window with backdrop, resize and close handling
doc/org-present.txt         :help org-present
tests/run.lua               the runner: loads every tests/*_spec.lua
tests/helpers.lua           T.case, T.eq, T.stub (restored after each case)
tests/unit_spec.lua         pure functions: parse, wrap, markup, colors, runners
tests/present_spec.lua      a real deck opened in headless Neovim
docs/                       demo.org, the deck that shows every feature; demo.tape/demo.lua
                            record demo.gif from it; shots/ are stills; record-ghostty.sh
                            records demo-ghostty.gif, the README's demo, in Ghostty
.github/workflows/          ci.yml (stylua, tests on Neovim v0.11.0, stable, nightly), demo.yml
```

## Rules you must follow

### Code

1. **Neovim 0.11+.** Use no API newer than 0.11; CI runs v0.11.0, stable and nightly. Raising
   the minimum is a breaking change: README, help file and CI matrix change together.
2. **No required dependencies.** Optional ones load with `pcall(require, ...)` and the plugin
   works without them (nvim-orgmode only colors Org text; snacks.nvim and ImageMagick only
   show pictures). Never require nvim-orgmode's parser.
3. **Loading a module runs nothing.** Work starts in `setup()` or `:OrgPresent`.
4. **Pure logic stays pure.** Parsing (`slides.lua`), layout (`draw.lua`) and `markup.lua` take
   values and return values, no window or buffer state, so unit tests can call them.
5. **Colors come from the color scheme.** No hard-coded colors; derive them in `colors.lua` and
   let users override through `highlights`. Every group is linked or derived, and re-applied on
   `ColorScheme`.
6. **Every key is an action** in `config.actions`, rebindable through `keys`, and listed by `?`.
   A new action needs its entry in config, the help popup, the help file and the README.
7. **The user's buffer is never modified.** The deck renders into its own scratch buffers;
   `e` leaves to edit the source and saving rebuilds the deck in place.
8. **Annotate public types** with LuaLS annotations (`---@class`, `---@field`, `---@param`).
9. Style is stylua's (2 spaces, 100 columns); `make lint` must be clean.

### Tests

10. **A bug fix gets the test that would have caught it**, in the same commit.
11. Pure functions get a case in `unit_spec.lua`; anything that opens windows, maps keys or
    reacts to events gets a case in `present_spec.lua`.
12. Replace what a case must not really call (`vim.notify`, `nvim_get_hl`, …) with `T.stub`;
    it is restored after each case.
13. **Tests passing is not "it looks right".** For anything visual, run the Demo workflow and
    look at `docs/shots/`.

## Definition of done

- [ ] `make lint` clean.
- [ ] `make test` passes locally.
- [ ] After pushing, CI is green on Neovim v0.11.0, stable and nightly. A failure only on
      nightly may be upstream: check before bending the code around it.
- [ ] Visible change: Demo workflow run (`gh workflow run demo.yml`), artifact downloaded,
      `docs/demo.gif` and `docs/shots/` updated if they changed; `docs/record-ghostty.sh`
      re-run for `docs/demo-ghostty.gif`.
- [ ] Docs updated (below).

## Keep the docs true

| You changed | Update |
|---|---|
| an option (new, default, meaning) | `config.lua` types and defaults, help file SETUP, README Configure |
| a key or action | `config.lua`, the `?` popup, help file KEYS, README |
| slide syntax (keywords, drawers, blocks) | help file WRITING SLIDES, README Features |
| a runner or how code runs | `run.lua`, help file RUNNING CODE |
| a highlight group | `colors.lua`, help file COLORS |
| an event, `current()` / `run()`, or the `blocks` hook | help file EXTENDING |
| user-visible behaviour | README |
| commands, rules or layout in this file | CLAUDE.md |

## Releases

Semver tags with GitHub releases (`vX.Y.Z`); users may pin a tag.

1. Patch for fixes, minor for features, major for breaking changes (options removed or
   renamed, a raised Neovim minimum).
2. Tag on `main` with CI green: `git tag vX.Y.Z && git push origin vX.Y.Z`.
3. `gh release create vX.Y.Z --title vX.Y.Z --notes ...`: one bullet per user-visible change,
   written for users, not a commit list.
4. Then update the pin in dotfiles (`config/nvim/lazy-lock.json`) with a commit
   `Update org-present.nvim to vX.Y.Z`.

## Project conventions

- **Commits**: imperative subject (≤ 72 characters), body explaining the problem and the fix.
  One concern per commit. Do not commit until the checks above pass.
- **Language**: code, comments, docs and commit messages in English.
- **Comments** say why, not what.

## Trying a change in a real terminal

Pictures and large titles only show in a terminal with the kitty graphics protocol, so tests
cannot see them. lazy.nvim loads modules through its own loader, which ignores a runtime path
added with `--cmd 'set rtp^=…'`: load the working copy through `package.preload` instead.

```lua
local dev = vim.fn.expand("~/dev/org-present.nvim/lua/org-present/")
for _, file in ipairs(vim.fn.readdir(dev)) do
  local name = file:gsub("%.lua$", "")
  package.preload[name == "init" and "org-present" or "org-present." .. name] = loadfile(dev .. file)
end
```

## Pitfalls that already bit this project

- snacks.nvim given only a position for a picture saw the link's text after it, drew an anchor
  icon and put the picture one row below. Pass the link's range so the picture takes its place.
- vhs records in a browser terminal without the kitty graphics protocol: the demo GIF cannot
  show pictures or large titles. `docs/shots/pictures.png` and `docs/shots/large-*.png` come
  from a real terminal (Ghostty) with `title_font` set, on `docs/demo.org`'s slides (see
  "Trying a change in a real terminal"). So does `docs/demo-ghostty.gif`, the README's demo:
  `docs/record-ghostty.sh` records it (macOS, Ghostty, Screen Recording permission), one still per
  key. Re-run it when `docs/demo.org` or anything it shows changes. It puts the stills together
  with one palette for every frame: a palette per frame mixed colors between frames.
- snacks.nvim lays a picture in a line of text over the cells it fits in plus one on each side,
  and adds a taller picture's rows below its line by itself. A formula's stand-in in the text is
  as wide as snacks will draw it (`max_width` two cells less), and a display formula is one row.
- magick reads `label:<text>` as a format string: a title with `%w` was drawn as `0`, and one
  starting with `@` drew the file it named. The text goes to magick on its input
  (`label:@-`), never in the command.
