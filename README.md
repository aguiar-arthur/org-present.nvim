# org-present.nvim

Present an Org file as slides, inside Neovim.

![org-present.nvim: a deck with steps, notes, code that runs and the key list](docs/demo.gif)

With one font size in a terminal, weight comes from color and shape: each slide's title sits on a
band with a drop shadow, code sits on a panel with its language and runs in place, lists and
checkboxes get symbols, quotes a bar, and emphasis loses its markers. Colors come from your color
scheme, and everything is Neovim's own text, so it looks right in any terminal and any theme.

- Slides from headlines, a cover from `#+TITLE`, `#+AUTHOR` and `#+DATE`
- Steps inside a slide with `#+PAUSE`, speaker notes in a `:NOTES:` drawer
- Runs a code block on the slide and draws its output in the panel: Lua inside Neovim, bash,
  python, node, ruby, babashka, or a runner of your own
- A footer with a timer, a progress bar, the steps and `3 / 12`
- Jump to a slide by count or by title, rebuild on save, pictures where the terminal can show them
- `User` events, a `current()` function and custom block drawing to extend it

## Requirements

- Neovim 0.11 or newer
- [nvim-orgmode](https://github.com/nvim-orgmode/orgmode) for Org files' colors (optional)
- [snacks.nvim](https://github.com/folke/snacks.nvim) to show pictures (optional)

## Install

With [lazy.nvim](https://github.com/folke/lazy.nvim):

```lua
{
  "aguiar-arthur/org-present.nvim",
  ft = "org",
  cmd = "OrgPresent",
  opts = {},
}
```

## Use

`:OrgPresent` in an Org file starts at the slide under the cursor. `n` / `p` move, `5G` jumps,
`o` picks a slide by its title, `Tab` / `Shift-Tab` go from block to block, `r` runs the code
block under the cursor, `N` shows the notes, `e` edits the slide, `?` lists every key and `q`
ends it.

```org
#+TITLE: A talk
#+AUTHOR: Me

* Why
:NOTES:
Start with the story.
:END:
- one reason
#+PAUSE
- and *another*

* How
#+begin_src lua
print(vim.version())
#+end_src
```

## Configure

`setup` is optional; every option, runner, color and event is in `:help org-present`.

```lua
require("org-present").setup({
  width = 100,
  keys = { run = { "r", "<CR>" } },
  highlights = { title = { bg = "#ff79c6", fg = "#282a36", bold = true } },
  runners = { python = { "uv", "run", "python", "-c" } },
})
```

## Tests

`make test` runs the suite in a headless Neovim; `make lint` checks the style with StyLua.

## License

MIT
