# CLAUDE.md

Guide for Claude Code (and humans) working on org-present.nvim: a Neovim plugin, in Lua, that
presents an Org file as slides in a floating window. Title bands, code that runs on the slide,
steps (`#+PAUSE`), speaker notes (`:NOTES:` drawer), pictures, and colors taken from the user's
color scheme. It parses the `.org` text itself; nvim-orgmode and snacks.nvim are optional.

## Read first

| Doc | When |
|---|---|
| [README.md](README.md) | What users see: install, features, configure; the long parts are under `docs/` |
| [doc/org-present.txt](doc/org-present.txt) | The reference: keys, slide syntax, runners, setup, colors, events |
| [COOKBOOK.md](COOKBOOK.md) | How to write slides: an example to copy for each thing a deck can do |
| `lua/org-present/pure/config.lua` | The option types (`OrgPresentConfig`) and defaults |

## Commands

```sh
make test   # nvim --headless --clean -l tests/run.lua; prints "N cases, all passed"
make lint   # stylua --check .
stylua .    # format
```

## Map

```text
plugin/org-present.lua      defines :OrgPresent; nothing else runs at startup

Four layers, a folder each under lua/org-present/; a module's layer is its folder, and only
init.lua stays at the top. A module requires modules of its own layer or of the ones below, and
tests/layers_spec.lua holds that, and the rest of what is said of each layer here.

1. Pure: values in, values out. No window, buffer, highlight, process, file or timer.
pure/config.lua             option types, defaults, actions, merge() with validation
pure/slides.lua             parse an Org buffer into slides: title, body, steps, notes
pure/include.lua            `#+INCLUDE:` lines replaced by the files; a file is read through a
                            function the caller gives, so tests need no disk
pure/blocks.lua             where `#+begin_` blocks are; nothing else reads the fences
pure/markup.lua             Org emphasis spans (*bold*, /italic/, =verbatim=, …), `#+KEY:` lines
pure/glyphs.lua             the characters entities, superscripts and subscripts are drawn as
pure/cells.lua              how wide a text is on the screen, in columns: cells, pad, cut
pure/draw.lua               layout: wrap, bands, titles' task marks, output rows, what a command
                            printed as rows, picture links
pure/grid.lua               a table's rows as a grid of virtual text: borders, cells that break
                            into lines, columns that shrink to fit
pure/footer.lua             the bar under a slide, the clock, the spinner of a running block
pure/canvas.lua             the marks of one part of a slide: mark, hide, paint
pure/inline.lua             what a row shows in place of its markup: emphasis, links, symbols
pure/panels.lua             blocks drawn on the slide: quote, centered text, the code panel
pure/decorate.lua           how the rows of a slide are dressed: headings, lists, tables and the
                            plan of steps, put together from canvas, inline and panels
pure/latex.lua              LaTeX math and diagrams in a slide's text: find them, or write a
                            formula as text
pure/paging.lua             where a slide taller than its window may be cut into pages, from the
                            height of each row; clean breaks between things, loose ones between
                            rows; a `#+SPLIT` line is a cut asked for
pure/lettering.lua          large titles: the magick command of a text and its size
pure/colors.lua             the palette worked out from the color scheme's colors, a lookup the
                            caller gives

2. Machine: what this computer does, files, programs and the terminal. No buffer or window.
machine/files.lua           reads a file from disk: what the session gives `include.lua` to read
                            with
machine/run.lua             built-in runners per language, run a src block with a timeout
machine/cache.lua           where pictures are kept, and the queue that makes them, a few at a
                            time, the ones a slide waits for first
machine/images.lua          whether pictures can be made and shown here, and why not; a cell's size
machine/inscribe.lua        large titles: the font, the cached picture, magick drawing it
machine/typeset.lua         draw a formula or a diagram as a picture: LaTeX, then magick

3. Screen: buffers, windows, highlights and pictures.
screen/window.lua           floating window with backdrop, resize and close handling
screen/cursor.lua           hides the cursor on a slide until the presenter moves it
screen/ui.lua               hiding the editor's lines, the keys popup, the speaker notes
screen/highlights.lua       sets the highlight groups from the palette, again on ColorScheme
screen/extmarks.lua         puts decorate's plan in the slide's buffer, and calls the `blocks`
                            option
screen/outputs.lua          what is drawn under a code block, ours and other plugins'
screen/pictures.lua         place pictures with snacks.nvim: centering, loading, labels
screen/titles.lua           large titles and headings as pictures
screen/tables.lua           tables of an Org buffer being edited drawn as grids, but for the one the
                            cursor is in (`:OrgPresentTables`, the `tables` option)
screen/formulas.lua         formulas and diagrams: their stand-ins in the text, and pictures
screen/page.lua             the rows of a slide, title and step, from the room it has; no window
screen/pages.lua            measures the rows of the slide drawn, asks `paging` for the pages and
                            hides the rows of the others with `conceal_lines`, so every row keeps
                            its number (outputs are keyed by it); `state.part` is the page shown
screen/render.lua           draw the current slide and its footer; go to a slide
screen/prefetch.lua         make the pictures of every slide ahead of time

4. Presentation: one from start to end, what its keys do, what is told of it.
presentation/session.lua    one presentation: its state, window and autocmds, start to end;
                            current() is the one going on
presentation/actions.lua    what each key does
presentation/exec.lua       run the block under the cursor, with a turning mark
presentation/health.lua     :checkhealth org-present; the environment is passed in, so tests fake it
init.lua                    setup(), start(), current(), run(), clear_cache()

doc/org-present.txt         :help org-present
tests/run.lua               the runner: loads every tests/*_spec.lua
tests/helpers.lua           T.case, T.eq, T.stub (restored after each case)
tests/*_spec.lua            one per subject: slides, draw, paging, tables, latex, typeset, lettering, inscribe, run,
                            colors, config and layers call functions; session, titles, pictures and
                            formulas open a real deck in headless Neovim
docs/                       dependencies.md is the full list of what the plugin uses; math-and-diagrams.md,
                            running-code.md and troubleshooting.md hold what the README only sums up; diagrams/ are
                            LaTeX templates the README offers, with their pictures and how to use them;
                            demo.org, the deck that shows every feature; record-ghostty.sh
                            presents it with demo.lua in Ghostty and makes demo-ghostty.gif,
                            demo.mp4 (video.swift) and shots/, what the README shows
.github/workflows/          ci.yml (stylua, tests on Neovim v0.11.0, stable, nightly)
                            security.yml (gitleaks, zizmor)
```

## Rules you must follow

### Code

1. **Neovim 0.11+.** Use no API newer than 0.11; CI runs v0.11.0, stable and nightly. Raising
   the minimum is a breaking change: README, help file and CI matrix change together.
2. **No required dependencies.** Optional ones load with `pcall(require, ...)` and the plugin
   works without them (nvim-orgmode only colors Org text; snacks.nvim and ImageMagick only
   show pictures). Never require nvim-orgmode's parser.
3. **Loading a module runs nothing.** Work starts in `setup()` or `:OrgPresent`.
4. **Layers.** Every module is in one of the four layers of the map, and requires modules of its
   own layer or of the ones below, with no cycle. The pure layer takes values and returns values:
   no window, buffer or highlight, no process, file or timer, and a file is read only through a
   function the caller gives, so unit tests can call it. The machine layer touches no buffer or
   window. A new module goes in the folder of its layer, and `tests/layers_spec.lua` holds all of this.
   Where one module does both a pure thing and an effect, split it: the pure half keeps the name.
5. **Colors come from the color scheme.** No hard-coded colors; derive them in `colors.lua` and
   let users override through `highlights`. Every group is linked or derived, and re-applied on
   `ColorScheme`.
6. **Every key is an action** in `config.actions`, rebindable through `keys`, and listed by `?`.
   A new action needs its entry in config, the help popup, the help file and the README.
7. **The user's buffer is never modified.** The deck renders into its own scratch buffers;
   `e` leaves to edit the source and saving rebuilds the deck in place.
8. **Annotate public types** with LuaLS annotations (`---@class`, `---@field`, `---@param`).
   Every field of the presentation's `state` is declared in `OrgPresentState` (`session.lua`):
   what the last draw found goes in `state.view`, the latest wish of what waits in
   `state.pending`.
9. Style is stylua's (2 spaces, 100 columns); `make lint` must be clean.

### Tests

10. **A bug fix gets the test that would have caught it**, in the same commit.
11. Pure functions get a case in the spec of their module; anything that opens windows, maps keys
    or reacts to events gets one in `session_spec.lua` or the spec of what it draws. The fakes for
    snacks.nvim and large titles are in `tests/helpers.lua`.
12. Replace what a case must not really call (`vim.notify`, `nvim_get_hl`, …) with `T.stub`;
    it is restored after each case.
13. **Tests passing is not "it looks right".** For anything visual, run `docs/record-ghostty.sh`
    and look at `docs/shots/`.

## Definition of done

- [ ] `make lint` clean.
- [ ] `make test` passes locally.
- [ ] After pushing, CI is green on Neovim v0.11.0, stable and nightly. A failure only on
      nightly may be upstream: check before bending the code around it.
- [ ] Visible change: `docs/record-ghostty.sh` run and the stills in `docs/shots/` committed if
      they changed. The GIF and the video are binary and every version stays in the history
      for good: commit them only with a release, never with each feature.
- [ ] Docs updated (below).

## Keep the docs true

| You changed | Update |
|---|---|
| an option (new, default, meaning) | `config.lua` types and defaults, help file SETUP, README Configure |
| a key or action | `config.lua`, the `?` popup, help file KEYS, README |
| slide syntax (keywords, drawers, blocks) | help file WRITING SLIDES, README Features (and `docs/math-and-diagrams.md` for LaTeX), `COOKBOOK.md` |
| a runner or how code runs | `run.lua`, help file RUNNING CODE |
| a highlight group | `colors.lua` (the palette), help file COLORS |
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

- **Commits**: imperative subject (≤ 72 characters: check with
  `git log -1 --format=%s | awk '{print length}'`), body explaining the problem and the fix.
  One concern per commit. Do not commit until the checks above pass.
- **Language**: code, comments, docs and commit messages in English.
- **Comments** say why, not what.

## Trying a change in a real terminal

Pictures and large titles only show in a terminal with the kitty graphics protocol, so tests
cannot see them. lazy.nvim loads modules through its own loader, which ignores a runtime path
added with `--cmd 'set rtp^=…'`: load the working copy through `package.preload` instead.

```lua
local dev = vim.fn.expand("~/dev/org-present.nvim/lua/org-present/")
package.preload["org-present"] = loadfile(dev .. "init.lua")
for _, layer in ipairs({ "pure", "machine", "screen", "presentation" }) do
  for _, file in ipairs(vim.fn.readdir(dev .. layer)) do
    local name = file:gsub("%.lua$", "")
    package.preload["org-present." .. layer .. "." .. name] = loadfile(dev .. layer .. "/" .. file)
  end
end
```

## Pitfalls that already bit this project

- snacks.nvim given only a position for a picture saw the link's text after it, drew an anchor
  icon and put the picture one row below. Pass the link's range so the picture takes its place.
- A browser terminal, such as the one vhs records in, shows no pictures or large titles, so the
  README's demo, video and stills come from `docs/record-ghostty.sh` in a real Ghostty (macOS,
  Screen Recording permission), one still per key. Re-run it when `docs/demo.org` or anything it
  shows changes; a still the README needs is named in its `shot` line. It puts the GIF's stills
  together with one palette for every frame: a palette per frame mixed colors between frames.
- snacks.nvim lays a picture in a line of text over the cells it fits in plus one on each side,
  and adds a taller picture's rows below its line by itself. A formula's stand-in in the text is
  as wide as snacks will draw it (`max_width` two cells less), and a display formula is one row.
- magick reads `label:<text>` as a format string: a title with `%w` was drawn as `0`, and one
  starting with `@` drew the file it named. The text goes to magick on its input
  (`label:@-`), never in the command.
