<div align="center">

# org-present.nvim

**Your notes are already a talk.**

Present an Org file as slides without leaving Neovim:<br>
big titles, code that runs on the slide, math, diagrams and pictures, in your own color scheme.

[![CI](https://github.com/aguiar-arthur/org-present.nvim/actions/workflows/ci.yml/badge.svg)](https://github.com/aguiar-arthur/org-present.nvim/actions/workflows/ci.yml)
[![Release](https://img.shields.io/github/v/release/aguiar-arthur/org-present.nvim)](https://github.com/aguiar-arthur/org-present.nvim/releases)
[![Neovim](https://img.shields.io/badge/Neovim-0.11%2B-57A143?logo=neovim&logoColor=white)](https://neovim.io)
[![License](https://img.shields.io/github/license/aguiar-arthur/org-present.nvim)](LICENSE)

![A whole talk in Ghostty, sped up: titles and subtitles, lists and tables, links and symbols, speaker notes, steps, code running on the slide and lit a few lines at a time, math, flowcharts and other diagrams, a slide picker, the file behind the slides and a light theme](docs/demo-ghostty.gif)

The same 48 seconds [as a video](docs/demo.mp4), from [`docs/demo.org`](docs/demo.org).

[Dependencies](#dependencies) · [Install](#install) · [Writing a deck](#writing-a-deck) ·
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
sleep 2; echo "hello from $(basename "$SHELL")"
#+end_src
```

![That Org text as a slide: a large title, two code panels, and the output of each block under its code](docs/shots/slide-code.png)

That is the whole slide: no front matter, no layout, no theme file.

## Dependencies

**You need Neovim 0.11 or newer, and nothing else to start.** Text slides, code, notes, steps and
themes work with it alone. Everything below adds one thing and has a fallback, so install only what
you want:

| You want | Add | Without it |
|---|---|---|
| Pictures on slides | [snacks.nvim](https://github.com/folke/snacks.nvim), ImageMagick and a [terminal that shows pictures](#terminals) | a label with the picture's name |
| Large titles and headings | the same, and a font | titles are text on a colored band |
| LaTeX math and diagrams | the same, a TeX and Ghostscript | formulas are text, diagrams show their source |
| Running code with `r` | the language's program (`python3`, `node`, …) | the panel says it is not installed |
| Org colors inside slides | [nvim-orgmode](https://github.com/nvim-orgmode/orgmode) | plainer text |

### Getting them

On macOS, with Homebrew, one line for each thing you want:

```sh
brew install imagemagick fontconfig    # pictures and large titles
brew install ghostscript               # math and diagrams ...
brew install --cask mactex-no-gui      # ... with a TeX
brew install --cask ghostty            # a terminal that shows all of it
```

On Linux, install the same programs with your package manager.

Not sure what you have? With the plugin installed, `:checkhealth org-present` lists what is found
and what each missing piece costs.

### Terminals

| Terminal | Large titles, pictures, math |
|---|---|
| [Ghostty](https://ghostty.org), [Kitty](https://sw.kovidgoyal.net/kitty/) | yes |
| inside tmux, in one of those | yes; snacks.nvim turns tmux's passthrough on (if pictures do not show, add `set -g allow-passthrough on` to `tmux.conf`) |
| [WezTerm](https://wezterm.org) | not supported: snacks.nvim cannot draw pictures inside text there, so set `titles = "text"` |
| zellij | no, snacks.nvim does not support it |
| any other | no; the deck shows as text |

<details>
<summary><b>Every plugin, program and TeX package, and what it is for</b></summary>

**Neovim plugins**

| Plugin | What org-present uses it for | Needed |
|---|---|---|
| [snacks.nvim](https://github.com/folke/snacks.nvim) | its image module puts pictures, titles and formulas on the slide, and asks the terminal what it can show | for anything drawn as a picture |
| [nvim-orgmode](https://github.com/nvim-orgmode/orgmode) | colors the Org text inside a slide | no |

**Programs**

| Program | Comes from | What it does here |
|---|---|---|
| `magick` | ImageMagick | draws titles and headings; turns LaTeX's PDF into a picture of the right size; snacks.nvim reads and converts pictures with it |
| `gs` | Ghostscript | ImageMagick reads LaTeX's PDF through it, and does not install it |
| `fc-match` | fontconfig | finds the titles' font by name; not needed if `title_font` is a font file |
| `pdflatex` | MacTeX or TeX Live | typesets formulas and diagrams |
| `tectonic` | Tectonic | used instead when there is no `pdflatex`; it downloads packages as it needs them |
| `bash`, `sh`, `zsh` | macOS | run shell blocks |
| `python3`, `node`, `ruby` | Python, Node.js, Ruby | run blocks in those languages |
| `bb` | [babashka](https://babashka.org) | runs Clojure blocks |

Lua blocks need no program: they run inside Neovim.

**Inside MacTeX**

For each formula or diagram, org-present writes a small LaTeX document and runs
`pdflatex -no-shell-escape -interaction=nonstopmode -halt-on-error` on it. This is all it takes from
the TeX distribution:

| What | `tlmgr` package | Used |
|---|---|---|
| `pdflatex` | comes with every TeX | always |
| `standalone` class, which crops the page to the drawing | `standalone` | always |
| `preview.sty` and `varwidth.sty`, for the class's options | `preview`, `varwidth` | always |
| `amsmath`, `amssymb` | `amsmath`, `amsfonts` | always |
| `xcolor`, to draw in your theme's color | `xcolor` | always |
| `tikz` | `pgf` | `tikzpicture` |
| `tikz-cd` | `tikz-cd` | `tikzcd` |
| `forest` | `forest` | `forest` |
| `pgfgantt` | `pgfgantt` | `ganttchart` |
| `pgf-umlsd`, `etoolbox` | `pgf-umlsd`, `etoolbox` | `sequencediagram` |
| `circuitikz` | `circuitikz` | `circuitikz` |
| `pgfplots` | `pgfplots` | a `tikzpicture` with an `axis` |
| `pgf-pie` | `pgf-pie` | a `tikzpicture` with `\pie` |

MacTeX has all of them. With a minimal TeX, such as BasicTeX:

```sh
sudo tlmgr install standalone preview varwidth amsmath amsfonts xcolor \
  pgf tikz-cd forest pgfgantt pgf-umlsd etoolbox circuitikz pgfplots pgf-pie
```

Your own `#+LATEX_HEADER` lines may ask for more.

</details>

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

Want to see everything first? Present [`docs/demo.org`](docs/demo.org). To write your own,
[`COOKBOOK.md`](COOKBOOK.md) has a slide to copy for each thing a deck can do, for you or for an AI
agent.

## Writing a deck

Each level-1 headline is a slide; the presentation starts at the one under the cursor.

| In the file | On the slide |
|---|---|
| `#+TITLE`, `#+AUTHOR`, `#+DATE` before the first headline | a cover |
| `* Headline` | a slide and its title (`level` changes which depth is a slide) |
| `** Subheading`, `*** …` | headings inside the slide; the first depth is drawn large |
| `#+PAUSE` | the rest of the slide waits for the next `n` |
| `#+STARTUP: steplists` | each item of a list after the first is a step, as if a `#+PAUSE` followed it (or the `step_lists` option) |
| `:NOTES:` … `:END:` | speaker notes, shown with `N` |
| `- item`, `+ item`, `1. item`, nested | bullets and numbers |
| `- [ ]`, `- [X]`, `- [-]` | checkboxes |
| `- term :: text` | a description item: the term in color, the `::` a dash |
| `-----` | a rule across the slide |
| `*bold*`, `/italic/`, `_underline_`, `=verbatim=`, `~code~`, `+strike+` | styled, without the markers |
| `\| a \| b \|` with a `\|---\|` rule | a table, drawn as a grid; a row of `<l>` `<r>` `<c>` or `<r10>` sets sides and widths |
| `[[url][name]]`, `[[url]]` | the name, or the address, underlined; not clickable |
| `\alpha`, `\to`, `H_{2}O`, `m^{2}` | the symbols α, →, H₂O, m² |
| `#+begin_src lang` … `#+end_src` | a code panel you can run |
| `#+begin_src lang :hl 1,3-4;6` | the named lines bright and the rest dimmed; each `;` group is a step |
| `#+begin_quote` … `#+end_quote` | a quote with a bar |
| `#+begin_center` … `#+end_center` | its lines in the middle of the slide |
| `#+begin_comment` … `#+end_comment` | left out |
| any other `#+begin_…` block | a panel |
| `,*` or `,#+` starting a line of a `src` or `example` block | `*` or `#+`: the comma is how Org keeps the line from being a headline or a keyword |
| `[[file:diagram.png]]` alone on a line | the picture (png, jpg, gif, webp), path relative to the file |
| `$e^{i\pi}$`, `\(…\)` | math in a line of text |
| `\[…\]`, `$$…$$`, `\begin{align}` … | math on its own rows |
| `\begin{tikzpicture}` … | a [diagram](#diagrams-and-charts-with-latex) |
| `#+LATEX_HEADER: …` | added to what LaTeX typesets |
| `COMMENT` headline, `:noexport:` tag | left out of the deck |
| `#+INCLUDE: "part.org"` | that file's lines, so a talk can live in several files; `src lang`, `example`, `quote` and `:lines "5-10"` work too |
| `#+DURATION: 30` | the footer's clock reads `12:30 / 30:00`, in the warning color when you are late |
| `TODO`, `[#A]`, `:tags:` on a subheading | colored; left out of a slide's title |
| other drawers, `#+KEY:` lines | not shown |
| `#+STARTUP: latexpreview` / `nolatexpreview` | math drawn, or kept as text, for this file |

## What you get

### Titles, subtitles and text

<table>
  <tr>
    <td><img src="docs/shots/slide-cover.png" alt="A cover with its title in very large letters, then the author and date"></td>
    <td><img src="docs/shots/slide-text.png" alt="A slide with a large title, a large subtitle, two smaller headings and styled text"></td>
  </tr>
  <tr>
    <td align="center">A cover from <code>#+TITLE</code>, <code>#+AUTHOR</code> and <code>#+DATE</code></td>
    <td align="center">Titles and subtitles large, deeper headings as text</td>
  </tr>
</table>

A slide's title is three rows tall, the headlines one level below it two, and the cover's title
four. Deeper ones stay at the size of the text. Long titles break between words, and `T` switches
between large and text while you present.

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

**The cache.** Titles, formulas and diagrams are all made in the background when the presentation
starts, a few at a time, from the slide on screen onward (a slide you jump to goes first); the footer shows `◌ 12` while 12 are still being made. They are
kept in `~/.cache/nvim/org-present`, one small PNG per title, color, font and size. A new color
scheme or font makes new ones. `:OrgPresentClearCache` removes them, and also retries a font or
ImageMagick installed since.

</details>

### Lists, tables, steps and notes

<table>
  <tr>
    <td><img src="docs/shots/slide-lists.png" alt="Bullets, numbers, checkboxes and a table on one slide"></td>
    <td><img src="docs/shots/slide-notes.png" alt="A slide with its speaker notes open in a box at the bottom"></td>
  </tr>
  <tr>
    <td align="center">Bullets, numbers, checkboxes and tables</td>
    <td align="center"><code>:NOTES:</code> drawers, shown with <code>N</code></td>
  </tr>
</table>

`#+PAUSE` reveals a slide in steps, `#+begin_quote` gets a bar, and the footer keeps the time, the
progress, the step and the slide count.

**A list one item at a time.** Writing a `#+PAUSE` after every item is tedious. Turn on
`step_lists` in `setup`, or put `#+STARTUP: steplists` at the top of one file
(`nosteplists` turns it off there): the first item shows with the text before it, and each of the
others, with its sub-items, is a step.

**Keeping time.** `#+DURATION: 30` (minutes, or `1:30`) makes the footer's clock read
`12:30 / 30:00`. It takes the warning color when the time is up or when more of it has gone than
of the slides.

**Description lists and rules.** `- latency :: time from request to response` shows its term in
color with a dash for the `::`, and a line of five dashes, `-----`, is drawn across the slide.

**Headlines.** Below the slide's title, a `TODO` or `DONE` keyword, a `[#A]` priority and the
`:tags:` each get a color.

### Tables

```org
| Region | Requests | p99    |
| <l>    | <r>      | <r>    |
|--------+----------+--------|
| north  | 12 000   | 80 ms  |
| south  | 9 400    | 210 ms |
```

A table is drawn as a grid with borders, so the columns need not line up in the file. Rows above
the first rule are the header, and each further rule is a line between rows. A column where half
the cells are numbers is right-aligned, as in Org. A row of alignment cookies, `<l>`, `<r>` or
`<c>`, sets a column's side, and a number (`<r10>`) cuts it to that width; the row itself is not
shown. A table wider than the slide shrinks its widest columns and ends their cells in `…`.
Emphasis, links and symbols work in a cell.

![A slide with a link, symbols, a table drawn as a grid with its header and a right-aligned column, and a description list](docs/shots/slide-tables.png)

The slide is the one in [`docs/demo.org`](docs/demo.org): a link, `H₂O` and `α → β`, the table above
and a description list.

### Links and symbols

```org
Read [[https://orgmode.org/manual/][the Org manual]]; water is H_{2}O and \alpha \to \beta.
```

A link shows its description (or its address, when it has none) underlined in a link color, with
the target and brackets hidden; lines break by what shows. It is for the audience to read, not to
click. Org's entities, such as `\alpha`, `\to`, `\leq` and `\infty` (99 in all), are drawn as the
symbol, and a script in braces as small digits, signs and letters. Text in `~code~` or `=verbatim=`
is never changed, and neither is `snake_case`.

### Splitting a deck

```org
#+INCLUDE: "parts/intro.org"
#+INCLUDE: "src/add.lua" src lua :lines "1-6"
```

`#+INCLUDE:` is replaced by the file's lines, so a long talk can live in several files: headlines
in the file are slides, in place. With `src lang`, `example` or `quote` the file goes in such a
block, and `:lines "5-10"` takes lines 5 to 9, as in Org. Paths are relative to the file that names
them, includes nest up to five deep, and a missing file or a loop shows a line saying so. Slides
are rebuilt when the deck is saved, not an included file.
### Code that runs on the slide

`Tab` goes to a block and `r` runs it. A turning mark shows it is running, then the output lands in
the block's panel, errors in their own color, and `R` clears it. See
[Running code](#running-code) for the languages.

**Walking through code.** `:hl` on the `#+begin_src` line keeps some lines bright and dims the rest:

```org
#+begin_src lua :hl 1;2-3;4
local a = 1
local b = 2
local c = a + b
print(c)
#+end_src
```

Lines count from the first line of code and a group is single lines and ranges (`1,3-4`). Groups
separated by `;` are shown one per step, so `n` walks through the code. Org ignores the `:hl`
argument.

![A code panel with its second and third lines bright and the others dimmed, and three step dots in the footer](docs/shots/slide-lines.png)
### Math, in a line and on its own

<table>
  <tr>
    <td><img src="docs/shots/slide-inline-math.png" alt="Formulas inside sentences and list items"></td>
    <td><img src="docs/shots/slide-math.png" alt="An integral, aligned equations, a matrix and a definition by cases"></td>
  </tr>
  <tr>
    <td align="center">In a line of text</td>
    <td align="center">On rows of their own</td>
  </tr>
</table>

```org
* Math as it prints
Euler's identity, $e^{i\pi} + 1 = 0$, sits in a line of text.

\[ \int_0^\infty e^{-x^2}\,dx = \frac{\sqrt{\pi}}{2} \]
```

<details>
<summary><b>How math is drawn</b></summary>

`$…$` and `\(…\)` sit in a line of text, one row tall. `\[…\]`, `$$…$$` and math environments
(`equation`, `align`, `gather`, `multline`) get rows of their own, centered. Formulas are made in the
background when the presentation starts, with `pdflatex` or `tectonic`, and share the titles' cache.

Without LaTeX or pictures, a formula in a line is text with Unicode where it has a character
(`$\alpha^2 \le \frac{a}{b}$` reads `α² ≤ a/b`) and one on its own rows shows its LaTeX on a panel.
`math = false`, or `#+STARTUP: nolatexpreview` in the file, keeps them as text. Keep formulas in a
line short: a fraction there comes out small.

`math_scale = 1.5` draws display formulas and diagrams half again as large (they shrink to fit the
slide). A formula in a line of text keeps the text's size.

</details>

### Diagrams and charts, with LaTeX

Write one in the deck, and it is drawn like a formula:

<table>
  <tr>
    <td><img src="docs/shots/slide-diagram.png" alt="A flowchart from a file to large or text titles"></td>
    <td><img src="docs/shots/slide-sequence.png" alt="A sequence diagram between you, Neovim and a program"></td>
  </tr>
  <tr>
    <td align="center">Flowcharts</td>
    <td align="center">Sequence diagrams</td>
  </tr>
</table>
<table>
  <tr>
    <td><img src="docs/shots/slide-chart.png" alt="A bar chart beside a line chart"></td>
    <td><img src="docs/shots/slide-gantt.png" alt="A Gantt chart of the week before a talk"></td>
  </tr>
  <tr>
    <td align="center">Charts</td>
    <td align="center">Gantt charts</td>
  </tr>
</table>

```org
#+LATEX_HEADER: \usetikzlibrary{positioning}

* How a deck is shown
\begin{tikzpicture}[every node/.style={draw, rounded corners, minimum height=8mm}]
  \node (a) {talk.org};
  \node[right=of a] (b) {slides};
  \draw[->] (a) -- (b);
\end{tikzpicture}
```

| In a slide | Draws |
|---|---|
| `\begin{tikzpicture}` | flowcharts, state machines, mind maps, anything TikZ; charts with an `axis` (pgfplots), pies with `\pie` |
| `\begin{sequencediagram}` | sequence diagrams |
| `\begin{forest}` | trees |
| `\begin{ganttchart}` | Gantt charts |
| `\begin{tikzcd}` | commutative diagrams |
| `\begin{circuitikz}` | electric circuits |

A diagram takes your theme's text color on a clear background, and is shrunk to fit the slide.
`#+LATEX_HEADER` lines add libraries, packages and your own commands, as in Org mode, to diagrams and
formulas alike. If LaTeX cannot draw one, the slide shows its source under what LaTeX said. Inside
`#+begin_src latex` it stays code.

**With colors of your own**, build the picture yourself and link it. These six start from a
[template](docs/diagrams), already in Dracula's colors:

![Six diagrams in Dracula colors: a flowchart, a sequence diagram, a state machine, a bar chart, a tree and a Gantt chart](docs/diagrams/overview.png)

Copy [`flowchart.tex`](docs/diagrams/flowchart.tex), [`sequence.tex`](docs/diagrams/sequence.tex),
[`state.tex`](docs/diagrams/state.tex), [`bars.tex`](docs/diagrams/bars.tex),
[`tree.tex`](docs/diagrams/tree.tex) or [`gantt.tex`](docs/diagrams/gantt.tex), with
[`colors.tex`](docs/diagrams/colors.tex), beside your deck, edit it, and:

```sh
pdflatex flowchart.tex
magick -density 220 flowchart.pdf -background '#282A36' -alpha remove -alpha off flowchart.png
```

```org
[[file:flowchart.png]]
```

`#282A36` is Dracula's background: use your color scheme's, here and in `colors.tex`.

### Pictures

![A diagram shown in place of its Org link, centered on the slide](docs/shots/slide-picture.png)

A link alone on its line, `[[file:images/flow.png]]`, shows the picture in its place.

### Your color scheme

![The code slide in a light theme: the title, panels and footer follow the new colors](docs/shots/slide-light.png)

The same code slide after `:set background=light | colorscheme default`. Titles are redrawn in the
new colors, and `highlights` overrides any of them.

### And the small things

- `o` picks a slide by its title, `5G` jumps to slide 5, `e` leaves to edit the slide you are on.
- The cursor stays out of sight until you move it.
- Quotes get a bar, lists get bullets, and `*emphasis*` shows without its markers.
- `COMMENT` and `:noexport:` headlines, and `#+begin_comment` blocks, stay out of the deck.
- `#+begin_center` puts its lines in the middle of the slide.
- Your file is never modified: the slides are drawn in buffers of their own.
- `User` events and a `current()` function, for your statusline or your own automation.

## Commands

| Command | Does |
|---|---|
| `:OrgPresent` | present the current Org file, from the slide under the cursor |
| `:OrgPresent text` / `large` | the same, with titles as text or large for this time |
| `:OrgPresentClearCache` | remove the cached pictures, and try again a font or program installed since |
| `:checkhealth org-present` | what is found, and what a slide loses without what is not |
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
  step_lists = false, -- a step for each list item after the first (or #+STARTUP: steplists)
  titles = "large", -- or "text"
  title_font = "", -- a font file or a fontconfig name; "" is monospace bold
  math = true, -- LaTeX as pictures, or false for text
  math_scale = 1, -- display formulas and diagrams this much larger than the text, such as 1.5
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
| Anything missing or plain | `:checkhealth org-present` lists what is found and what each missing piece costs |
| Titles are text | check [Dependencies](#dependencies) and [Terminals](#terminals); `T` warns when something is missing |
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

**Can I put text in two columns?** Not yet. Use a table, or two slides.

**Are links clickable?** No. A link shows its text for the audience to read.

**Do I need nvim-orgmode?** No. With it, the Org text inside the slides is colored too.

**Does it run code on its own?** No, only when you press `r`.

## Contributing

`make test` runs the suite in a headless Neovim and needs only Neovim; `make lint` checks the style
with [StyLua](https://github.com/JohnnyMorganz/StyLua). The demo, the video and the stills come from
`docs/demo.org`, recorded in Ghostty by `docs/record-ghostty.sh`. That needs macOS, Ghostty with the
Screen Recording permission, ImageMagick, `swiftc` (Xcode command line tools), and nvim-orgmode,
dracula.nvim and snacks.nvim in `.demo/`.

## License

[MIT](LICENSE)
