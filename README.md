<div align="center">

# org-present.nvim

**Your notes are already a talk.**

Present an Org file as slides without leaving Neovim:<br>
big titles, code that runs on the slide, math and pictures, in your own color scheme.

[![CI](https://github.com/aguiar-arthur/org-present.nvim/actions/workflows/ci.yml/badge.svg)](https://github.com/aguiar-arthur/org-present.nvim/actions/workflows/ci.yml)
[![Release](https://img.shields.io/github/v/release/aguiar-arthur/org-present.nvim)](https://github.com/aguiar-arthur/org-present.nvim/releases)
[![Neovim](https://img.shields.io/badge/Neovim-0.11%2B-57A143?logo=neovim&logoColor=white)](https://neovim.io)
[![License](https://img.shields.io/github/license/aguiar-arthur/org-present.nvim)](LICENSE)

![A talk in Ghostty: large titles, steps, speaker notes, code run on the slide, pictures, LaTeX math, and a switch to a light theme](docs/demo-ghostty.gif)

[Quick start](#quick-start) · [What you get](#what-you-get) · [Keys](#keys) ·
[What it needs](#what-it-needs) · [Configure](#configure) · [FAQ](#faq)

</div>

## Why present from your editor?

You already wrote the notes in Org, and the code already runs on your machine. So why copy both
into a slide app, screenshot the code and hope the demo still works? Type `:OrgPresent` and the
file *is* the talk.

- **Nothing to export.** The deck is the `.org` file you keep in git. Save it and the open
  presentation rebuilds itself.
- **Demos that are real.** Press `r` on a code block and its output appears right under it, on the
  slide.
- **Titles the back row can read.** A terminal has one font size; org-present draws titles and
  headings large anyway.
- **It looks like your setup.** Every color comes from your color scheme, dark or light.
- **It still works over SSH.** Where pictures cannot show, titles become colored bands and the talk
  goes on.

## Write this, present this

```org
* Code runs on the slide
=Tab= goes to a block, =r= runs it, and the output lands in its panel.

#+begin_src lua
local words = { "slides", "in", "neovim" }
print(table.concat(words, " "):upper())
#+end_src

#+begin_src bash
echo "hello from $(basename "$SHELL")"
#+end_src

#+begin_src python
print(sum(range(1, 11)))
#+end_src
```

![That Org text as a slide: a large title, three code panels, and the output of the Lua and bash blocks under their code](docs/shots/slide-code.png)

That is the whole slide: no front matter, no layout, no theme file.

## Quick start

**1. Install** with [lazy.nvim](https://github.com/folke/lazy.nvim):

```lua
{
  "aguiar-arthur/org-present.nvim",
  version = "*", -- the latest release; leave it out to follow main
  dependencies = { "folke/snacks.nvim" }, -- shows large titles, pictures and math
  ft = "org",
  cmd = "OrgPresent",
  opts = {
    -- your terminal's font, for the large titles; `fc-list : family` lists the names
    -- title_font = "JetBrains Mono:bold",
  },
}
```

For large titles, also install ImageMagick (`brew install imagemagick`) and use
[Ghostty](https://ghostty.org), [Kitty](https://sw.kovidgoyal.net/kitty/) or
[WezTerm](https://wezterm.org), also inside tmux. See [What it needs](#what-it-needs).

**2. Write a deck**, `talk.org`:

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

**3. Present it:** `:OrgPresent`. `n` / `p` move, `r` runs code, `?` lists every key, `q` ends.

Want to see everything first? Present [`docs/demo.org`](docs/demo.org).

## What you get

### Large titles and headings

<table>
  <tr>
    <td><img src="docs/shots/slide-cover.png" alt="A cover with its title in very large letters, then the author and date"></td>
    <td><img src="docs/shots/slide-lists.png" alt="A slide with a large title, large headings, a checklist and a table"></td>
  </tr>
  <tr>
    <td align="center">A cover from <code>#+TITLE</code>, <code>#+AUTHOR</code> and <code>#+DATE</code></td>
    <td align="center">Large headings, checkboxes and tables</td>
  </tr>
</table>

A slide's title is three rows tall, the headlines one level below it two, and the cover's title
four. Long titles break between words. `T` switches between large and text while you present.

<details>
<summary><b>Choosing the font, text titles and the cache</b></summary>

**The font.** Give `title_font` your terminal's font so the slide looks like one piece, as a name
fontconfig knows (`fc-list : family` lists them) or a file:

```lua
require("org-present").setup({ title_font = "JetBrains Mono:bold" })
-- or: title_font = "~/Library/Fonts/JetBrainsMonoNerdFont-Bold.ttf"
```

Without one it uses fontconfig's `monospace:bold`. A name fontconfig does not have leaves the titles
as text rather than drawing them in another font. A title breaks into lines as if the font were
monospace.

**Text titles.** Where pictures cannot show, and for the moment a picture is being made, a title is
text on a colored band with a drop shadow. To choose that anyway:

| When | How |
|---|---|
| always | `setup({ titles = "text" })` |
| for one presentation | `:OrgPresent text` (or `:OrgPresent large` over `titles = "text"`) |
| while presenting | `T` |

**The cache.** Titles are drawn when the presentation starts and kept in
`~/.cache/nvim/org-present`, one small PNG per title, color, font and size. A new color scheme or
font makes new ones. `:OrgPresentClearCache` removes them, and also retries a font or ImageMagick
installed since.

</details>

### Code that runs on the slide

`Tab` goes to a block and `r` runs it; a turning mark shows it is running, then the output lands in
the block's panel, errors in their own color, and `R` clears it. Built in: **Lua** (inside Neovim), **bash**, **sh**, **zsh**,
**Python**, **JavaScript** (Node), **Ruby** and **Clojure** (babashka). Commands run in the deck's
folder with a 30 second limit. [Add your own](#configure) for any other language. Output drawn by
another plugin, such as [sniprun](https://github.com/michaelb/sniprun), shows in the panel too.

### Speaker notes and steps

![A slide with its speaker notes open in a box at the bottom, above the footer's timer, progress bar and slide count](docs/shots/slide-notes.png)

`#+PAUSE` reveals a slide in steps. A `:NOTES:` drawer holds what you want to remember and `N`
shows it. The footer keeps the time, the progress, the step and the slide count.

### Math and pictures

<table>
  <tr>
    <td><img src="docs/shots/slide-math.png" alt="A formula inside a line of text and others on rows of their own"></td>
    <td><img src="docs/shots/slide-picture.png" alt="A diagram shown in place of its Org link"></td>
  </tr>
  <tr>
    <td align="center">LaTeX, drawn as it prints</td>
    <td align="center">A link on its own line shows the picture</td>
  </tr>
</table>

```org
* Math as it prints
Euler's identity, $e^{i\pi} + 1 = 0$, sits in a line of text.

\[ \int_0^\infty e^{-x^2}\,dx = \frac{\sqrt{\pi}}{2} \]

* Architecture
[[file:images/flow.png]]
```

<details>
<summary><b>How math is drawn</b></summary>

`$…$` and `\(…\)` sit in a line of text, one row tall. `\[…\]`, `$$…$$` and math environments
(`equation`, `align`, `gather`, `multline`) get rows of their own, centered. Formulas are made when
the presentation starts, with `pdflatex` or `tectonic`, and share the titles' cache.

Without LaTeX or pictures, a formula in a line is text with Unicode where it has a character
(`$\alpha^2 \le \frac{a}{b}$` reads `α² ≤ a/b`) and one on its own rows shows its LaTeX on a panel.
`math = false`, or `#+STARTUP: nolatexpreview` in the file, keeps them as text. Keep formulas in a
line short: a fraction there comes out small.

</details>

### Your color scheme

![The code slide in a light theme: the title, panels and footer follow the new colors](docs/shots/slide-light.png)

The same code slide after `:set background=light | colorscheme default`. Titles are redrawn in the
new colors, and `highlights` overrides any of them.

### And the small things

- `o` picks a slide by its title, `5G` jumps to slide 5, `e` leaves to edit the slide you are on.
- The cursor stays out of sight until you move it.
- Quotes get a bar, lists get bullets, and `*emphasis*` shows without its markers.
- `COMMENT` and `:noexport:` headlines stay out of the deck.
- Your file is never modified: the slides are drawn in buffers of their own.
- `User` events and a `current()` function, for your statusline or your own automation.

## Keys

| Key | Does |
|---|---|
| `n` `l` `Space` `→` | next step or slide |
| `p` `h` `Backspace` `←` | previous step or slide |
| `gg` / `G` | first / last slide; with a count, that slide |
| `o` | pick a slide by its title |
| `Tab` / `Shift-Tab` | next / previous block |
| `r` / `R` | run the code block / clear the output |
| `N` | speaker notes |
| `T` | large titles or text |
| `e` | edit this slide |
| `?` | list every key |
| `q` `Esc` | end |

Every one of them can be [changed](#configure).

## What it needs

Only Neovim 0.11 or newer. The rest adds to it, and each part has a fallback:

| For | Install | Without it |
|---|---|---|
| Large titles | [snacks.nvim](https://github.com/folke/snacks.nvim), ImageMagick, fontconfig and a terminal with the kitty graphics protocol | titles are text on a colored band |
| Pictures | snacks.nvim, ImageMagick and such a terminal | a label with the picture's name |
| Math | what pictures need, and `pdflatex` or `tectonic` | formulas are text |
| Running a language | its program (`python3`, `node`, `ruby`, `bb`, a shell); Lua needs none | the panel says it is not installed |
| Org colors inside slides | [nvim-orgmode](https://github.com/nvim-orgmode/orgmode) | plainer text |

## Configure

`setup` is optional.

```lua
require("org-present").setup({
  width = 100, -- columns of the slide window
  margin = 2, -- rows left free above and below it
  titles = "large", -- or "text"
  title_font = "JetBrains Mono:bold",
  math = true, -- LaTeX as pictures, or false for text
  keys = { run = { "r", "<CR>" } },
  highlights = { title = { bg = "#ff79c6", fg = "#282a36", bold = true } },
  runners = { python = { "uv", "run", "python", "-c" } },
})
```

`:help org-present` has every option, color, event and runner, and how to draw a block your own way.

## FAQ

**Why are my titles text?** Large titles need everything in the first row of
[What it needs](#what-it-needs); `T` warns when something is missing. Check `title_font` against
`fc-list : family`, then run `:OrgPresentClearCache` so what you installed since is tried again.

**Can the rest of the text be bigger?** A terminal has one font size, so make it bigger for the
talk (`Cmd +` in most terminals); the slide reflows.

**Blocks flash when I change slides.** A cursor animation plugin draws a cursor of its own. Turn
it off while presenting; with [smear-cursor](https://github.com/sphamba/smear-cursor.nvim):

```lua
vim.api.nvim_create_autocmd("User", {
  pattern = { "OrgPresentEnter", "OrgPresentLeave" },
  callback = function(ev)
    require("smear_cursor").enabled = ev.match == "OrgPresentLeave"
  end,
})
```

**Can I export to PDF or HTML?** No, it presents the file where it is. The file stays plain Org, so
your usual export still works for handouts.

**Does it read Markdown?** No, only Org files.

**Do I need nvim-orgmode?** No. With it, the Org text inside the slides is colored too.

**Does it run code on its own?** No, only when you press `r`.

## Contributing

`make test` runs the suite in a headless Neovim and `make lint` checks the style with StyLua. The
demo and the stills come from `docs/demo.org`, recorded in Ghostty by `docs/record-ghostty.sh`.

## License

[MIT](LICENSE)
