# org-present.nvim

[![CI](https://github.com/aguiar-arthur/org-present.nvim/actions/workflows/ci.yml/badge.svg)](https://github.com/aguiar-arthur/org-present.nvim/actions/workflows/ci.yml)
[![Release](https://img.shields.io/github/v/release/aguiar-arthur/org-present.nvim)](https://github.com/aguiar-arthur/org-present.nvim/releases)
[![Neovim](https://img.shields.io/badge/Neovim-0.11%2B-57A143?logo=neovim&logoColor=white)](https://neovim.io)
[![License](https://img.shields.io/github/license/aguiar-arthur/org-present.nvim)](LICENSE)

**Your notes are already a talk.** Present an Org file as slides without leaving Neovim: code that
runs on the slide, pictures, large titles, steps and speaker notes, in your own color scheme.

![A deck with steps, notes, code that runs on the slide and a switch to a light theme](docs/demo.gif)

## Why

- **Nothing to export.** The deck is the `.org` file you already keep in git; save it and the
  open presentation rebuilds itself.
- **Live code.** `Tab` to a block, `r` to run it: the output lands in the block's panel.
- **Any terminal, any theme.** Everything is Neovim's own text, so it works over SSH and inside
  tmux, and its colors come from your color scheme.
- **Made for a terminal.** Titles sit on a band with a drop shadow, code on a panel, lists and
  checkboxes get symbols, quotes a bar, and emphasis loses its markers. Where the terminal shows
  pictures, titles and headings can be [large](#large-titles).

<table>
  <tr>
    <td><img src="docs/shots/cover.png" alt="The cover, from #+TITLE and #+AUTHOR"></td>
    <td><img src="docs/shots/notes.png" alt="A slide revealed in steps, with its speaker notes open"></td>
  </tr>
  <tr>
    <td align="center">A cover from <code>#+TITLE</code> and <code>#+AUTHOR</code></td>
    <td align="center">Steps with <code>#+PAUSE</code>, notes with <code>N</code></td>
  </tr>
  <tr>
    <td><img src="docs/shots/code.png" alt="Lua and bash blocks run on the slide, their output in the panel"></td>
    <td><img src="docs/shots/lists.png" alt="Headings, a checklist with nested items and a table with a colored header"></td>
  </tr>
  <tr>
    <td align="center">Code that runs where it is</td>
    <td align="center">Headings, lists and tables</td>
  </tr>
  <tr>
    <td><img src="docs/shots/quote.png" alt="A quote with a bar, and a numbered list revealed step by step"></td>
    <td><img src="docs/shots/keys.png" alt="The list of keys, opened with ?"></td>
  </tr>
  <tr>
    <td align="center">Quotes and steps</td>
    <td align="center">Every key, with <code>?</code></td>
  </tr>
</table>

The same slide in two color schemes: nothing to configure, the colors follow `:colorscheme`.

<table>
  <tr>
    <td><img src="docs/shots/code.png" alt="A slide in Dracula"></td>
    <td><img src="docs/shots/light.png" alt="The same slide in Neovim's default light theme"></td>
  </tr>
  <tr>
    <td align="center">Dracula</td>
    <td align="center">Neovim's default, light</td>
  </tr>
</table>

## Quick start

1. Install it with [lazy.nvim](https://github.com/folke/lazy.nvim):

   ```lua
   {
     "aguiar-arthur/org-present.nvim",
     version = "*", -- the latest release; leave it out to follow main
     ft = "org",
     cmd = "OrgPresent",
     opts = {
       -- a font file, for large titles where pictures show (see Large titles)
       -- title_font = "~/Library/Fonts/JetBrainsMonoNerdFont-Bold.ttf",
     },
   }
   ```

2. Write a deck, `talk.org`:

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

3. `:OrgPresent`. `n` / `p` move, `?` lists every key, `q` ends it.

To see every feature in one deck, present [`docs/demo.org`](docs/demo.org): it is the deck in the
demo above.

## Features

**Looks.** A title band with a drop shadow, code on a panel with its language, `◆` / `◇` for
deeper headlines, `•` / `◦` bullets, `✔` / `☐` checkboxes, a bar for quotes, a colored table
header, emphasis without its markers. Long text breaks between words; a code line too wide ends
in `…`. Pictures sit centered on the slide, and titles can be [large](#large-titles).

**Presents.** A cover from `#+TITLE`, `#+AUTHOR` and `#+DATE`, larger still with large titles; steps
with `#+PAUSE`; speaker notes
in a `:NOTES:` drawer; `COMMENT` and `:noexport:` headlines left out. A footer with a timer, a
progress bar, the steps and `3 / 12`. `5G` jumps, `o` picks a slide by its title, `Tab` /
`Shift-Tab` go from block to block, `e` leaves to edit the slide, saving rebuilds it in place.

**Runs code.** `r` runs the block under the cursor and draws its output in the panel, errors in
their own color: Lua inside Neovim, bash, sh, zsh, python, node, ruby, babashka, or a runner of
your own. Output from another plugin, such as [sniprun](https://github.com/michaelb/sniprun), is
drawn into the panel too.

**Extends.** `User` events (`OrgPresentEnter`, `OrgPresentSlide`, `OrgPresentLeave`), a
`current()` function for a statusline, custom drawing for a block kind or language, every key and
color configurable.

## Pictures

A line holding only a link to a picture shows it on the slide, centered (and, alone on its slide,
in the middle of the room below the title):

```org
* Architecture
[[file:images/flow.png]]
```

![A slide in Ghostty with a diagram shown in place of its link](docs/shots/pictures.png)

Pictures show in terminals that speak the kitty graphics protocol, such as
[Ghostty](https://ghostty.org), [Kitty](https://sw.kovidgoyal.net/kitty/) and
[WezTerm](https://wezterm.org), also inside tmux. They need
[snacks.nvim](https://github.com/folke/snacks.nvim) and ImageMagick (`magick`). Anywhere else the
slide shows a label with the picture's name in its place, and the rest of the deck is unchanged.

## Large titles

A terminal draws every character at one size. Give the plugin a font file and, where pictures show,
it draws a slide's title three rows tall, each headline one level below it two rows tall, and the
cover's title four rows tall with its author and date two:

```lua
require("org-present").setup({ title_font = "~/Library/Fonts/JetBrainsMonoNerdFont-Bold.ttf" })
```

<table>
  <tr>
    <td><img src="docs/shots/large-cover.png" alt="The cover with a large title, author and date"></td>
    <td><img src="docs/shots/large-headings.png" alt="A slide with a large title and large headings above a checklist and a table"></td>
  </tr>
  <tr>
    <td align="center">The cover</td>
    <td align="center">A title and its headings</td>
  </tr>
</table>

ImageMagick draws the text into pictures in your theme's colors (the title takes the band's), kept
in Neovim's cache and made for every slide when the presentation starts; snacks.nvim shows them like
any other picture. Anywhere pictures do not show, and until they are made, titles stay text. Your
terminal's font keeps the slide looking like one piece; a title breaks into lines as if the font
were monospace.

## Requirements

- Neovim 0.11 or newer
- [nvim-orgmode](https://github.com/nvim-orgmode/orgmode) to color the Org text (optional)
- [snacks.nvim](https://github.com/folke/snacks.nvim) and ImageMagick for pictures and large titles
  (optional)

## Configure

`setup` is optional; every option, runner, color and event is in `:help org-present`.

```lua
require("org-present").setup({
  width = 100,
  keys = { run = { "r", "<CR>" } },
  highlights = { title = { bg = "#ff79c6", fg = "#282a36", bold = true } },
  runners = { python = { "uv", "run", "python", "-c" } },
  title_font = "~/Library/Fonts/JetBrainsMonoNerdFont-Bold.ttf",
})
```

## FAQ

**Can the text be bigger?** A terminal has one font size, so make the font bigger for the talk
(`Cmd +` in most terminals); the slide reflows to the new size. Titles and headings can be
[larger](#large-titles), as pictures.

**Does it read Markdown?** No, only Org files.

**Do I need nvim-orgmode?** No. Without it the slides still render; with it the Org text inside
them is colored too.

## Tests

`make test` runs the suite in a headless Neovim; `make lint` checks the style with StyLua. The demo
above is recorded by the Demo workflow from `docs/demo.tape` and `docs/demo.org`.

## License

MIT
