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

[Requirements](#requirements) · [Install](#install) · [Writing a deck](#writing-a-deck) ·
[What you get](#what-you-get) · [Commands](#commands) · [Keys](#keys) · [Configure](#configure) ·
[Troubleshooting](#troubleshooting)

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

## Requirements

**Neovim 0.11 or newer is the only thing you must have.** Slides, code, notes, steps and themes work
with it alone. Everything else adds a feature, and each has a fallback:

| For | You need | Without it |
|---|---|---|
| Pictures on slides | [snacks.nvim](https://github.com/folke/snacks.nvim), ImageMagick and a [terminal that shows pictures](#terminals) | a label with the picture's name |
| Large titles and headings | what pictures need, and a font (see below) | titles are text on a colored band |
| LaTeX math | what pictures need, a TeX (`pdflatex` or `tectonic`) and Ghostscript | formulas are text, with Unicode symbols |
| Running code | the language's program (see [Running code](#running-code)) | the panel says it is not installed |
| Org colors inside slides | [nvim-orgmode](https://github.com/nvim-orgmode/orgmode) | plainer text |

**On macOS**, everything at once with Homebrew:

```sh
brew install imagemagick fontconfig ghostscript
brew install --cask ghostty mactex-no-gui
```

| Program | What it does here |
|---|---|
| `magick` (ImageMagick) | draws titles, headings and formulas, and converts pictures |
| `fc-match` (fontconfig) | finds the titles' font by name; not needed if `title_font` is a font file |
| `gs` (Ghostscript) | lets ImageMagick read the PDF that LaTeX makes; ImageMagick does not install it |
| `pdflatex` (MacTeX, TeX Live) or `tectonic` | typesets formulas |

A minimal TeX, such as BasicTeX, may also need `sudo tlmgr install standalone varwidth preview`.
On Linux, install the same programs with your package manager.

To see what is missing:

```sh
for c in magick fc-match gs pdflatex; do command -v $c >/dev/null || echo "missing: $c"; done
```

### Terminals

| Terminal | Large titles, pictures, math |
|---|---|
| [Ghostty](https://ghostty.org), [Kitty](https://sw.kovidgoyal.net/kitty/) | yes |
| inside tmux, in one of those | yes; snacks.nvim turns tmux's passthrough on (if pictures do not show, add `set -g allow-passthrough on` to `tmux.conf`) |
| [WezTerm](https://wezterm.org) | not supported: snacks.nvim cannot draw pictures inside text there, so set `titles = "text"` |
| zellij | no, snacks.nvim does not support it |
| any other | no; the deck shows as text |

## Install

With [lazy.nvim](https://github.com/folke/lazy.nvim):

```lua
{
  "aguiar-arthur/org-present.nvim",
  version = "*", -- the latest release; leave it out to follow main
  dependencies = { "folke/snacks.nvim" }, -- shows large titles, pictures and math
  ft = "org",
  cmd = "OrgPresent",
  keys = {
    { "<localleader>p", "<cmd>OrgPresent<cr>", ft = "org", desc = "Present the slides" },
  },
  opts = {
    -- your terminal's font, for the large titles; `fc-list : family` lists the names
    -- title_font = "JetBrains Mono:bold",
  },
}
```

With Neovim 0.12's own `vim.pack`:

```lua
vim.pack.add({
  "https://github.com/folke/snacks.nvim",
  "https://github.com/aguiar-arthur/org-present.nvim",
})
require("org-present").setup({}) -- optional
```

The plugin maps no key outside a presentation; the one above is yours to change.

## Quick start

**1. Write a deck**, `talk.org`:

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

**2. Present it:** `:OrgPresent`. `n` / `p` move, `r` runs code, `?` lists every key, `q` ends.

Want to see everything first? Present [`docs/demo.org`](docs/demo.org).

## Writing a deck

Each level-1 headline is a slide; the presentation starts at the one under the cursor.

| In the file | On the slide |
|---|---|
| `#+TITLE`, `#+AUTHOR`, `#+DATE` before the first headline | a cover |
| `* Headline` | a slide and its title (`level` changes which depth is a slide) |
| `** Subheading`, `*** …` | headings inside the slide; the first depth is drawn large |
| `#+PAUSE` | the rest of the slide waits for the next `n` |
| `:NOTES:` … `:END:` | speaker notes, shown with `N` |
| `- item`, `+ item`, `1. item`, nested | bullets and numbers |
| `- [ ]`, `- [X]`, `- [-]` | checkboxes |
| `*bold*`, `/italic/`, `_underline_`, `=verbatim=`, `~code~`, `+strike+` | styled, without the markers |
| `\| a \| b \|` with a `\|---\|` rule | a table |
| `#+begin_src lang` … `#+end_src` | a code panel you can run |
| `#+begin_quote` … `#+end_quote` | a quote with a bar |
| any other `#+begin_…` block | a panel |
| `[[file:diagram.png]]` alone on a line | the picture (png, jpg, gif, webp), path relative to the file |
| `$e^{i\pi}$`, `\(…\)` | math in a line of text |
| `\[…\]`, `$$…$$`, `\begin{align}` … | math on its own rows |
| `COMMENT` headline, `:noexport:` tag | left out of the deck |
| other drawers, `#+KEY:` lines, TODO keywords, priorities | not shown |
| `#+STARTUP: latexpreview` / `nolatexpreview` | math drawn, or kept as text, for this file |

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

`Tab` goes to a block and `r` runs it. A turning mark shows it is running, then the output lands in
the block's panel, errors in their own color, and `R` clears it. See
[Running code](#running-code) for the languages.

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

### Diagrams and charts, with LaTeX

Anything LaTeX can draw can be on a slide. Write it in a `.tex` file, make a PNG of it, and link the
PNG in the deck:

![Six diagrams in Dracula colors: a flowchart, a sequence diagram, a state machine, a bar chart, a tree and a Gantt chart](docs/diagrams/overview.png)

| Kind | LaTeX package | Template |
|---|---|---|
| Flowchart | `tikz` | [`flowchart.tex`](docs/diagrams/flowchart.tex) |
| Sequence diagram | `pgf-umlsd` | [`sequence.tex`](docs/diagrams/sequence.tex) |
| State machine | `tikz`, `automata` library | [`state.tex`](docs/diagrams/state.tex) |
| Bar, line and scatter charts, histograms | `pgfplots` | [`bars.tex`](docs/diagrams/bars.tex) |
| Tree | `forest` | [`tree.tex`](docs/diagrams/tree.tex) |
| Gantt chart | `pgfgantt` | [`gantt.tex`](docs/diagrams/gantt.tex) |
| Commutative diagram | `tikz-cd` | |
| Pie chart | `pgf-pie` | |
| Electric circuit | `circuitikz` | |
| Mind map | `tikz`, `mindmap` library | |

Copy a template with [`colors.tex`](docs/diagrams/colors.tex) beside your deck, edit it, and build:

```sh
pdflatex flowchart.tex
magick -density 220 flowchart.pdf -background '#282A36' -alpha remove -alpha off flowchart.png
```

`#282A36` is Dracula's background: use your color scheme's, here and in `colors.tex`, so the picture
sits on the slide with no frame. Then:

```org
* How a deck is shown
[[file:flowchart.png]]
```

![A flowchart: talk.org is parsed, and a decision on pictures leads to large or text titles](docs/diagrams/flowchart.png)

MacTeX has all of these. A minimal TeX may need
`sudo tlmgr install standalone pgf pgfplots pgf-umlsd pgfgantt forest`.

**Straight in the deck.** TikZ cannot be written in a slide: formulas are typeset with `amsmath`
alone. Simple flows can, as math, with nothing to build:

```org
\[ \text{talk.org} \xrightarrow{\text{parse}} \text{slides} \xrightarrow{\text{draw}} \text{screen} \]
```

Matrices, `cases` and arrays work the same way.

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

## Commands

| Command | Does |
|---|---|
| `:OrgPresent` | present the current Org file, from the slide under the cursor |
| `:OrgPresent text` / `large` | the same, with titles as text or large for this time |
| `:OrgPresentClearCache` | remove the cached pictures, and try again a font or program installed since |
| `:help org-present` | the full reference |

### From Lua

| Call | Does |
|---|---|
| `require("org-present").setup(opts)` | set the [options](#configure); optional |
| `require("org-present").start({ titles = "text" })` | what `:OrgPresent` does |
| `require("org-present").current()` | `{ index, total, step, title }` while presenting, else `nil`; for a statusline |
| `require("org-present").run()` | run the block under the cursor |
| `require("org-present").clear_cache()` | what `:OrgPresentClearCache` does |

`User` events fire as you present: `OrgPresentEnter`, `OrgPresentSlide` (each move) and
`OrgPresentLeave`, with `data = { index, total, step, steps, title }`.

```lua
vim.api.nvim_create_autocmd("User", {
  pattern = "OrgPresentEnter",
  callback = function() vim.diagnostic.enable(false) end,
})
```

## Running code

`r` runs the block under the cursor, in the deck's folder, with a 30 second limit:

| Block language | Program |
|---|---|
| `lua` | none: runs inside Neovim, `print` is the output |
| `bash`, `sh`, `zsh` | that shell |
| `python` | `python3` |
| `javascript`, `js` | `node` |
| `ruby` | `ruby` |
| `clojure` | [babashka](https://babashka.org) (`bb`) |

Add or replace a language with `runners`. A list is a command that gets the code as its last
argument; a function gets the code and returns `{ code, stdout, stderr }`, and the editor waits for
it:

```lua
runners = {
  python = { "uv", "run", "python", "-c" },
  elixir = { "elixir", "-e" },
  go = function(code, ctx)
    local file = vim.fn.tempname() .. ".go"
    vim.fn.writefile(vim.split(code, "\n"), file)
    return vim.system({ "go", "run", file }, { cwd = ctx.dir, text = true }):wait()
  end,
  bash = false, -- no running bash blocks
}
```

Output that another plugin draws under a block, such as
[sniprun](https://github.com/michaelb/sniprun)'s virtual lines, shows in the panel too.

## Keys

| Key | Does | Action name |
|---|---|---|
| `n` `l` `Space` `→` | next step or slide | `next` |
| `p` `h` `Backspace` `←` | previous step or slide | `prev` |
| `gg` / `G` | first / last slide; with a count, that slide | `first`, `last` |
| `o` | pick a slide by its title | `overview` |
| `Tab` / `Shift-Tab` | next / previous block | `next_block`, `prev_block` |
| `r` / `R` | run the code block / clear the output | `run`, `clear` |
| `N` | speaker notes | `notes` |
| `T` | large titles or text | `titles` |
| `e` | edit this slide | `edit` |
| `?` | list every key | `help` |
| `q` `Esc` | end | `quit` |

## Configure

`setup` is optional. Every option, with its default:

```lua
require("org-present").setup({
  width = 100, -- columns of the slide window
  margin = 0, -- rows left free above and below it
  level = 1, -- stars of the headline that is a slide
  titles = "large", -- or "text"
  title_font = "", -- a font file or a fontconfig name; "" is monospace bold
  math = true, -- LaTeX as pictures, or false for text
  images = true, -- false: no pictures at all, titles and math as text
  keys = {}, -- by action name, such as { run = { "r", "<CR>" } }; replaces that action's keys
  highlights = {}, -- such as { title = { bg = "#ff79c6", fg = "#282a36", bold = true } }
  runners = {}, -- how to run a block, by language
  blocks = {}, -- draw a block kind or a language your own way
  output = { namespaces = { "sniprun" } }, -- other plugins' output to draw in the panel
})
```

An unknown option or action is an error that names it. `:help org-present` lists the highlight groups
and shows how to write a `blocks` function.

## Troubleshooting

| What you see | What to do |
|---|---|
| Titles are text | check [Requirements](#requirements) and [Terminals](#terminals); `T` warns when something is missing |
| Titles in the wrong font, or still text | compare `title_font` with `fc-list : family`, or give a font file |
| Formulas are text | install a TeX and Ghostscript; a formula LaTeX cannot typeset stays text too |
| You installed something and nothing changed | `:OrgPresentClearCache` |
| A picture shows only its name | the terminal, snacks.nvim or ImageMagick is missing, or the path is wrong (`(not found)`) |
| "No slides" | the file has no headline at `level` (one star by default) |
| "… is not installed" under a block | install that program, or set a runner |
| Blocks flash when changing slides | a cursor animation plugin draws its own cursor; turn it off while presenting (below) |
| The text is too small for the room | a terminal has one font size: make it bigger (`Cmd +`); the slide reflows |

With [smear-cursor](https://github.com/sphamba/smear-cursor.nvim):

```lua
vim.api.nvim_create_autocmd("User", {
  pattern = { "OrgPresentEnter", "OrgPresentLeave" },
  callback = function(ev)
    require("smear_cursor").enabled = ev.match == "OrgPresentLeave"
  end,
})
```

## FAQ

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
