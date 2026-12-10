# org-present.nvim

[![CI](https://github.com/aguiar-arthur/org-present.nvim/actions/workflows/ci.yml/badge.svg)](https://github.com/aguiar-arthur/org-present.nvim/actions/workflows/ci.yml)
[![Release](https://img.shields.io/github/v/release/aguiar-arthur/org-present.nvim)](https://github.com/aguiar-arthur/org-present.nvim/releases)
[![Neovim](https://img.shields.io/badge/Neovim-0.11%2B-57A143?logo=neovim&logoColor=white)](https://neovim.io)
[![License](https://img.shields.io/github/license/aguiar-arthur/org-present.nvim)](LICENSE)

**Your notes are already a talk.** Present an Org file as slides without leaving Neovim, with
titles drawn large in a terminal that has only one font size, code that runs on the slide,
pictures, steps and speaker notes, in your own color scheme.

![A talk in Ghostty: large titles, steps, notes, code run on the slide, LaTeX math, T switching titles to text and back, and a switch to a light theme](docs/demo-ghostty.gif)

## Why

- **Titles that read from the back of the room.** A terminal draws every character at one size;
  org-present draws titles and headings as pictures, in your terminal's font and your theme's
  colors, so they stand out like a slide's should. See [Large titles](#large-titles).
- **Nothing to export.** The deck is the `.org` file you already keep in git; save it and the open
  presentation rebuilds itself.
- **Live code.** `Tab` to a block, `r` to run it: the output lands in the block's panel.
- **Works anywhere.** Where a terminal cannot show pictures (over SSH, in a plain terminal), titles
  fall back to text on a colored band and the rest of the deck is unchanged.

## Quick start

1. Install it with [lazy.nvim](https://github.com/folke/lazy.nvim):

   ```lua
   {
     "aguiar-arthur/org-present.nvim",
     version = "*", -- the latest release; leave it out to follow main
     dependencies = { "folke/snacks.nvim" }, -- shows large titles and pictures
     ft = "org",
     cmd = "OrgPresent",
     opts = {
       -- your terminal's font; `fc-list : family` lists the names
       -- title_font = "JetBrains Mono:bold",
     },
   }
   ```

   For large titles, also install ImageMagick (`brew install imagemagick`) and use a terminal that
   shows pictures: [Ghostty](https://ghostty.org), [Kitty](https://sw.kovidgoyal.net/kitty/) or
   [WezTerm](https://wezterm.org), also inside tmux.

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

3. `:OrgPresent`. `n` / `p` move, `T` switches titles between large and text, `?` lists every key,
   `q` ends it.

To see every feature in one deck, present [`docs/demo.org`](docs/demo.org).

## Large titles

Titles are large by default. A slide's title is three rows tall, each headline one level below it
two rows tall, and the cover's title four rows tall with its author and date two. ImageMagick draws
the text into pictures in your theme's colors (the title takes the band's color) and snacks.nvim
shows them like any other picture.

<table>
  <tr>
    <td><img src="docs/shots/large-cover.png" alt="The cover, its title four rows tall and its author and date two"></td>
    <td><img src="docs/shots/large-headings.png" alt="A slide with a large title and large headings above a checklist and a table"></td>
  </tr>
  <tr>
    <td align="center">A cover from <code>#+TITLE</code>, <code>#+AUTHOR</code> and <code>#+DATE</code></td>
    <td align="center">A title three rows tall, its headings two</td>
  </tr>
</table>

**The font.** Give `title_font` your terminal's font so the slide looks like one piece, as a name
fontconfig knows (`fc-list : family` lists them) or a file:

```lua
require("org-present").setup({ title_font = "JetBrains Mono:bold" })
-- or: title_font = "~/Library/Fonts/JetBrainsMonoNerdFont-Bold.ttf"
```

Without one it uses fontconfig's `monospace:bold`. A name fontconfig does not have leaves the titles
as text rather than drawing them in another font. A title breaks into lines as if the font were
monospace.

**Titles as text.** Where pictures do not show, without ImageMagick or a font, and for the moment a
picture is being made, a title is text on a colored band with a drop shadow. To choose text anyway:

| | |
|---|---|
| always | `setup({ titles = "text" })` |
| for one presentation | `:OrgPresent text` (or `:OrgPresent large` over `titles = "text"`) |
| while presenting | `T` switches between the two |

**The cache.** The pictures are made for every slide when the presentation starts and kept in
Neovim's cache, `~/.cache/nvim/org-present`: one small PNG per title, color, font and size, so the
next presentation finds them made. A new color scheme or font makes new ones and the old ones stay.
Neovim also remembers, until it quits, which file each font name gave and which pictures failed.
`:OrgPresentClearCache` removes the pictures and forgets both, so a font or ImageMagick installed
since is tried again.

## A tour

These pictures are taken by the Demo workflow in a terminal that cannot show pictures, so their
titles are the text fallback.

<table>
  <tr>
    <td><img src="docs/shots/notes.png" alt="A slide revealed in steps, with its speaker notes open"></td>
    <td><img src="docs/shots/code.png" alt="Lua and bash blocks run on the slide, their output in the panel"></td>
  </tr>
  <tr>
    <td align="center">Steps with <code>#+PAUSE</code>, notes with <code>N</code></td>
    <td align="center">Code that runs where it is</td>
  </tr>
  <tr>
    <td><img src="docs/shots/quote.png" alt="A quote with a bar, and a numbered list revealed step by step"></td>
    <td><img src="docs/shots/keys.png" alt="The list of keys, opened with ?"></td>
  </tr>
  <tr>
    <td align="center">Quotes and steps</td>
    <td align="center">Every key, with <code>?</code></td>
  </tr>
  <tr>
    <td><img src="docs/shots/code.png" alt="A slide in Dracula"></td>
    <td><img src="docs/shots/light.png" alt="The same slide in Neovim's default light theme"></td>
  </tr>
  <tr>
    <td align="center">Dracula</td>
    <td align="center">Neovim's default, light: the colors follow <code>:colorscheme</code></td>
  </tr>
</table>

## Features

**Looks.** Large titles and headings, code on a panel with its language, `◆` / `◇` for deeper
headlines, `•` / `◦` bullets, `✔` / `☐` checkboxes, a bar for quotes, a colored table header,
emphasis without its markers. Long text breaks between words; a code line too wide ends in `…`.
Pictures sit centered on the slide, and LaTeX math is drawn as it prints.

**Presents.** A cover from `#+TITLE`, `#+AUTHOR` and `#+DATE`; steps with `#+PAUSE`; speaker notes
in a `:NOTES:` drawer; `COMMENT` and `:noexport:` headlines left out. A footer with a timer, a
progress bar, the steps and `3 / 12`. `5G` jumps, `o` picks a slide by its title, `Tab` /
`Shift-Tab` go from block to block, `T` switches titles between large and text, `e` leaves to edit
the slide, saving rebuilds it in place.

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

Pictures need the same as large titles: snacks.nvim, ImageMagick and a terminal that shows
pictures. Anywhere else the slide shows a label with the picture's name in its place.

## Math

LaTeX in the deck is drawn as it prints, as in Org mode's LaTeX preview: `$…$` and `\(…\)` in a
line of text, one row tall, and `\[…\]`, `$$…$$` or a math environment (`equation`, `align`,
`gather`, …) on rows of their own, centered.

```org
* Math as it prints
Euler's identity, $e^{i\pi} + 1 = 0$, sits in a line of text.

\[ \int_0^\infty e^{-x^2}\,dx = \frac{\sqrt{\pi}}{2} \]
```

![A slide with a formula in a line of text and two on their own rows](docs/shots/math.png)

Formulas need what pictures need and LaTeX (`pdflatex`, from TeX Live or MacTeX, or `tectonic`).
They are made when the presentation starts and kept in the same cache as the titles. Without them,
a formula in a line is text with Unicode where it has a character (`$\alpha^2 \le \frac{a}{b}$`
reads `α² ≤ a/b`) and one on its own rows shows its LaTeX on a panel. `math = false`, or
`#+STARTUP: nolatexpreview` in the file, keeps them as text. Keep formulas in a line short: they are
one row tall, so a fraction there comes out small.

## Requirements

- Neovim 0.11 or newer
- For large titles and pictures: [snacks.nvim](https://github.com/folke/snacks.nvim), ImageMagick
  (`magick`), a terminal that speaks the kitty graphics protocol, and fontconfig (`fc-match`) to
  find the titles' font by name. Without them the slides still work, with titles as text.
- For math: the above and LaTeX (`pdflatex` or `tectonic`). Without it formulas are text.
- [nvim-orgmode](https://github.com/nvim-orgmode/orgmode) to color the Org text (optional)

## Configure

`setup` is optional; every option, runner, color and event is in `:help org-present`.

```lua
require("org-present").setup({
  titles = "large", -- or "text"
  title_font = "JetBrains Mono:bold",
  math = true, -- LaTeX as pictures, or false for text
  width = 100,
  margin = 2, -- rows left free above and below the slide
  keys = { run = { "r", "<CR>" } },
  highlights = { title = { bg = "#ff79c6", fg = "#282a36", bold = true } },
  runners = { python = { "uv", "run", "python", "-c" } },
})
```

## FAQ

**Why are my titles text?** Large titles need snacks.nvim, ImageMagick, a font and a terminal that
shows pictures; `T` warns when they are not all there. Check `title_font` against `fc-list : family`,
then run `:OrgPresentClearCache` so a font or ImageMagick installed since is tried again.

**Can the rest of the text be bigger?** A terminal has one font size, so make the font bigger for
the talk (`Cmd +` in most terminals); the slide reflows to the new size.

**Does it read Markdown?** No, only Org files.

**Do I need nvim-orgmode?** No. Without it the slides still render; with it the Org text inside
them is colored too.

## Tests

`make test` runs the suite in a headless Neovim; `make lint` checks the style with StyLua. The demo
at the top is recorded in Ghostty from `docs/demo.org` by `docs/record-ghostty.sh`; the tour's
pictures are taken by the Demo workflow from `docs/demo.tape`.

## License

MIT
