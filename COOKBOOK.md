# Cookbook: writing slides

Everything a deck can do, with what to type for it. Each example is a whole slide: copy it, paste
it into an `.org` file and run `:OrgPresent`. It is written for people and for AI agents; agents
should also read [For AI agents](#for-ai-agents).

Installing, options and troubleshooting are in the [README](README.md).

**Contents:** [The model](#the-model) · [A deck to start from](#a-deck-to-start-from) ·
[Structure](#structure) · [Text](#text) · [Steps and notes](#steps-and-notes) ·
[Code](#code-that-runs) · [Math](#math) · [Diagrams and charts](#diagrams-and-charts) ·
[Pictures](#pictures) · [Fitting a slide](#fitting-a-slide) ·
[What does not render](#what-does-not-render) · [Splitting a deck](#splitting-a-deck) ·
[Presenting](#presenting) · [For AI agents](#for-ai-agents)

## The model

- One file is one talk. Each level-1 headline (`*`) is one slide.
- `#+TITLE`, `#+AUTHOR` and `#+DATE` before the first headline make the cover. Without `#+TITLE`
  there is no cover.
- Other text before the first headline is not shown.
- There are no layouts, themes or front matter. Colors come from the color scheme.
- A slide is read from top to bottom, in one column.

| What you need | What to write |
|---|---|
| a cover | `#+TITLE`, `#+AUTHOR`, `#+DATE` |
| a slide | `* Title` |
| a heading in a slide | `** Heading` |
| a list | `- item` |
| a term and its meaning | `- term :: meaning` |
| a line across the slide | `-----` |
| a table | `\| a \| b \|` |
| a table's columns aligned | `\| <l> \| <r> \|` under the header |
| a quote | `#+begin_quote` |
| lines in the middle | `#+begin_center` |
| code to run | `#+begin_src lua` |
| code with some lines lit | `#+begin_src lua :hl 1;2-3` |
| to reveal in steps | `#+PAUSE` |
| a list one item at a time | `#+STARTUP: steplists` |
| the time the talk should take | `#+DURATION: 30` |
| a link | `[[url][name]]` |
| a symbol or a small digit | `\alpha`, `H_{2}O`, `m^{2}` |
| a part of the talk in another file | `#+INCLUDE: "part.org"` |
| a note to yourself, not shown | `#+begin_comment` |
| speaker notes | `:NOTES:` … `:END:` |
| math in a sentence | `$x^2$` |
| math on its own | `\[ x^2 \]` |
| a diagram or chart | `\begin{tikzpicture}` … |
| a picture | `[[file:a.png]]` |
| a slide left out | `* COMMENT Title` or `:noexport:` |

## A deck to start from

```org
#+TITLE: Why the queue grows
#+AUTHOR: Ada
#+DATE: Team review

* The symptom
- requests wait longer every afternoon
- the servers are not at 100 %
#+PAUSE
- so *where* does the time go?

* The idea
:NOTES:
Say the formula out loud, then show the chart.
:END:
Waiting time grows without bound as utilization nears one:

\[ W = \frac{1}{\mu - \lambda} \]

* Try it
#+begin_src python
service = 10
for arrivals in (5, 8, 9, 9.9):
    print(arrivals, round(1 / (service - arrivals), 2))
#+end_src

* What we do
1. measure the arrival rate
2. keep utilization under 80 %
```

## Structure

### Cover

```org
#+TITLE: Why the queue grows
#+AUTHOR: Ada
#+DATE: Team review

* First slide
Text.
```

The title is drawn four rows tall and centered, with author and date under it. `#+DATE` is free
text, so it can hold a subtitle.

### Slide titles and headings

```org
* A slide's title is drawn large
** A heading one level down is large too
Text under it.

*** Deeper headings keep the size of the text
**** And this one
```

- `*` starts a slide. `**` is a large heading inside it. `***` and deeper are marked with `◇` and
  `•`.
- A title stays on one line up to about 40 characters, a cover's up to about 30. Longer ones break
  between words.
- Not shown in a title: `TODO` keywords, `[#A]` priorities, `[1/3]` cookies, tags and emphasis
  markers. A task's state shows as `○` (open), `✓` (`DONE`) or `✗` (`CANCELLED`) before the title.
- In a heading below the title (`***` and deeper), a `TODO` keyword is a badge in the color of its
  state (`TODO`, `NEXT`, `WAITING` and `HOLD` warm, `DONE` green, `CANCELLED` grey), and what a `DONE`
  or `CANCELLED` heading says is dimmed and struck out. The `[#A]` priority and the `:tags:` are
  colored. With large titles a heading is a picture, which holds no badge: it starts with the
  same mark as a title (`○`, `✓`, `✗`) and is drawn in the color of its state.
- Math is not drawn in titles or headings. Write `Little's law`, not `$L = \lambda W$`.

### Leaving slides out

```org
* This one is shown
Text.

* COMMENT A draft
Not in the deck.

* Notes to myself :noexport:
Not in the deck either.
```

## Text

### Paragraphs and emphasis

```org
* Emphasis
Text can be *bold*, /italic/, _underlined_, =verbatim=, ~code~ or +struck out+.

A long line breaks between words, so there is no need to wrap it yourself.
A new line in the file is a new line on the slide.
```

A marker opens after a space or `(`, `{`, `'`, `"`, `-`, and closes before a space or
punctuation: `a*b*c` stays as written. Emphasis does not nest.

### Symbols

```org
* Symbols
Water is H_{2}O, energy is E=mc^{2}, and \alpha \to \beta with \Delta x \leq 5.
```

Org's entities (`\alpha`, `\to`, `\leq`, `\infty`, `\times`, `\deg`, … 99 are known) are drawn as the
symbol, and a script in braces (`_{2}`, `^{2}`) as small digits, signs and letters. A script needs
something before it, and one with a letter that has no small form stays as written. A plain
underscore is left alone, so `snake_case` is safe. Text in `~code~` or `=verbatim=` is never
changed. A `\\` at the end of a line is hidden. For anything bigger, use math (below).

### Links

```org
* Links
Read [[https://orgmode.org/manual/][the Org manual]] or just [[https://orgmode.org]].
```

A link shows its description, or its address when it has none, underlined in the link's color.
The target and the brackets are hidden, and a line breaks only between words of what shows. A link
is not clickable: it is for the audience to read.

### Lists and checkboxes

```org
* Lists
- first level
  - second level
1. numbered
2. in order

- [X] done
- [-] half way
- [ ] not yet
```

Bullets show as `•`, nested ones as `◦`, checkboxes as `✔`, `◐` and `☐`.

A description list shows its term in color, with a dash for the `::`:

```org
- latency :: time from request to response
- throughput :: requests served per second
```

A line of five or more dashes, `-----`, is drawn as a rule across the slide.

### Tables

```org
* Tables
| Region | Requests | p99    |
|--------+----------+--------|
| north  |   12 000 | 80 ms  |
| south  |    9 400 | 210 ms |
```

The slide draws the table as a grid, so you do not need to align the columns in the file. Rows
above the first rule are the header, and every further `|---|` rule draws a line between rows.
A column where at least half the cells are numbers is right-aligned, as in Org, and emphasis
(`*bold*`) works in a cell. A table wider than the slide shrinks its widest columns, and a cell that no longer fits goes on to
more lines, between words, so nothing is lost. A column with a width of its own (`<r10>`, below)
is cut with `…` instead. Math is not drawn in a cell.

To choose a column's side yourself, add a row of alignment cookies, as Org does: `<l>`, `<r>` or
`<c>`. A number after it (`<r10>`, or `<10>` alone) cuts the column to that many columns. The row
is not shown on the slide.

```org
* Latency
| Region | Requests | p99    |
| <l>    | <r>      | <r>    |
|--------+----------+--------|
| north  | 12 000   | 80 ms  |
| south  | 9 400    | 210 ms |
```

### Quotes, examples and other blocks

```org
* Blocks
#+begin_quote
Premature optimization is the root of all evil.
-- Donald Knuth
#+end_quote

#+begin_example
$ uptime
 14:02  up 12 days, load averages: 7.80 6.10 5.40
#+end_example
```

A quote gets a bar, and its long lines break between words. A `#+begin_center` block puts each of
its lines in the middle of the slide, also breaking long ones between words, with no panel:

```org
#+begin_center
*One idea* per slide.
#+end_center
```

Any other `#+begin_…` block sits on a panel, shown exactly as written: **its lines are never
wrapped**. A `#+begin_comment` block is left out of the slide.

To show Org on a slide, put a comma before a `*` or `#+` that starts a line inside a `src` or
`example` block, as Org asks, or the line would be a headline and start a new slide. The comma is
not shown, and not run:

```org
* Writing a slide
#+begin_src org
,* Your first slide
,#+PAUSE
Some text
#+end_src
```

## Steps and notes

### Steps

```org
* One thing at a time
1. a line =#+PAUSE= on its own splits the slide
#+PAUSE
2. =n= shows the next part
#+PAUSE
3. and the footer counts them
```

Each step adds to the ones before it. `#+PAUSE` works between any two lines, but not inside a
block or a diagram.

To show a list one item at a time without a `#+PAUSE` after each, turn on `step_lists` in `setup`,
or put this at the top of the file:

```org
#+STARTUP: steplists
```

The first item shows with the text before it, and each of the other items of the list is a step,
with its sub-items. `#+STARTUP: nosteplists` turns it off for a file when the option is on.

### Keeping time

```org
#+DURATION: 30
```

Before the first headline, `#+DURATION:` says how long the talk should take, in minutes (`30`,
`30 min`) or as `1:30`. The footer's clock then reads `12:30 / 30:00`, and turns to the warning
color when the time is up or when more of it has gone than of the slides.

### Speaker notes

```org
* What the audience sees
:NOTES:
What only you see: press N to show or hide it.
- numbers you may be asked about
:END:
The slide itself.
```

Other drawers (`:PROPERTIES:`, …) and `#+KEY:` lines are not shown.

## Code that runs

`Tab` goes to a block, `r` runs it, `R` clears the output.

```org
* Lua runs inside Neovim
#+begin_src lua
local words = { "slides", "in", "neovim" }
print(table.concat(words, " "):upper())
#+end_src
```

```org
* Shell and Python
#+begin_src bash
echo "files here: $(ls | wc -l | tr -d ' ')"
#+end_src

#+begin_src python
print(sum(range(1, 101)))
#+end_src
```

```org
* JavaScript, Ruby and Clojure
#+begin_src js
console.log([1, 2, 3].map(x => x * x))
#+end_src

#+begin_src ruby
puts (1..5).reduce(:*)
#+end_src

#+begin_src clojure
(println (map #(* % %) (range 1 8)))
#+end_src
```

| Language | Needs |
|---|---|
| `lua` | nothing |
| `bash`, `sh`, `zsh` | the shell |
| `python` | `python3` |
| `javascript`, `js` | `node` |
| `ruby` | `ruby` |
| `clojure` | `bb` ([babashka](https://babashka.org)) |

Other languages show their code and do not run, unless the presenter adds a
[runner](README.md#running-code).

- **Each block runs alone.** No variables or definitions carry from one block to the next.
- Print what you want to show. The value of the last expression is not printed.
- It runs in the deck's folder, with a 30 second limit and no input.
- A line wider than the panel is cut with `…`. Keep code lines under 80 columns.

### Lighting lines

`:hl` on the `#+begin_src` line names the lines to keep bright; the rest of the panel dims. Lines
count from the first line of code, and a group is single lines and ranges, `1,3-4`. Groups
separated by `;` are shown one per step, so `n` walks through the code:

```org
* Walking through it
#+begin_src lua :hl 1;2-3;4
local a = 1
local b = 2
local c = a + b
print(c)
#+end_src
```

A slide with a block like that has one step per group, with whatever else it holds in each. Org
ignores the `:hl` argument.

## Math

Needs a LaTeX and a terminal that shows pictures; elsewhere it is shown as text.

### In a sentence

```org
* Math in a line
Euler's identity, $e^{i\pi} + 1 = 0$, sits in a line of text.

- the arrival rate is $\lambda$, the service rate $\mu$
- utilization is \(\rho = \lambda / \mu\)
```

No space just inside the dollars: `$x$`, not `$ x $`. A formula in a line is one row tall, so keep
it short; a fraction there is tiny. Prices such as `costs $5, then $10` stay as written: do not
escape the dollar.

### On its own rows

```org
* Math on its own
\[ \int_0^\infty e^{-x^2}\,dx = \frac{\sqrt{\pi}}{2} \]

\begin{align*}
  (a+b)^2 &= a^2 + 2ab + b^2 \\
  \sum_{k=1}^{n} k &= \frac{n(n+1)}{2}
\end{align*}

\[ A = \begin{pmatrix} 1 & 2 \\ 3 & 4 \end{pmatrix} \qquad
   |x| = \begin{cases} x & x \ge 0 \\ -x & x < 0 \end{cases} \]
```

- Start `\[`, `$$` or `\begin` at the beginning of a line.
- These environments are drawn on their own: `equation`, `align`, `gather`, `multline`,
  `eqnarray`, `flalign` (each also starred) and `displaymath`.
- Matrices and cases go inside `\[ … \]`.

## Diagrams and charts

Write them in the slide. They are drawn in the theme's text color on a clear background, and
shrunk to fit.

- Start `\begin{…}` at the beginning of a line.
- A library or a color goes in a `#+LATEX_HEADER:` line, anywhere in the file, usually at the top.
  The headers apply to every formula and diagram of the deck, so one broken header breaks all.
- If LaTeX cannot draw a diagram, the slide shows its source under LaTeX's error.

### Flowchart

```org
#+LATEX_HEADER: \usetikzlibrary{positioning,shapes.geometric,arrows.meta}

* Flowchart
\begin{tikzpicture}[
  node distance=8mm and 12mm,
  box/.style={draw, rounded corners, minimum height=9mm, inner xsep=3mm},
  ask/.style={draw, diamond, aspect=2, inner sep=1pt},
  go/.style={-{Stealth}, line width=1pt}]
  \node[box] (a) {request};
  \node[ask, right=of a] (b) {cached?};
  \node[box, above right=of b] (c) {answer};
  \node[box, below right=of b] (d) {compute};
  \draw[go] (a) -- (b);
  \draw[go] (b) |- node[near end, above] {yes} (c);
  \draw[go] (b) |- node[near end, below] {no} (d);
\end{tikzpicture}
```

### State machine

```org
#+LATEX_HEADER: \usetikzlibrary{positioning,automata,arrows.meta}

* States
\begin{tikzpicture}[->, >={Stealth}, node distance=34mm, line width=1pt,
  every state/.style={minimum size=18mm}]
  \node[state, initial] (i) {idle};
  \node[state, right=of i] (r) {running};
  \node[state, accepting, right=of r] (d) {done};
  \path (i) edge node[above] {run} (r)
        (r) edge node[above] {exit 0} (d)
        (r) edge[bend left=40] node[below] {clear} (i);
\end{tikzpicture}
```

### Sequence diagram

```org
* Who calls whom
\begin{sequencediagram}
  \newthread{u}{user}
  \newinst[3]{a}{api}
  \newinst[3]{d}{db}
  \begin{call}{u}{GET}{a}{200}
    \begin{call}{a}{query}{d}{rows}
    \end{call}
  \end{call}
\end{sequencediagram}
```

`\newthread{id}{name}` declares who starts, `\newinst[distance]{id}{name}` the others, and
`call` takes `{from}{message}{to}{reply}`.

### Tree

```org
* Tree
\begin{forest}
  for tree={draw, rounded corners, l sep=8mm, s sep=6mm}
  [deck [cover] [slide [steps] [notes]] [slide [code] [math]]]
\end{forest}
```

### Gantt chart

```org
* Plan
\begin{ganttchart}[hgrid, vgrid, x unit=11mm, y unit chart=8mm]{1}{8}
  \gantttitle{next eight weeks}{8} \\
  \ganttbar{design}{1}{3} \\
  \ganttbar{build}{3}{6} \\
  \ganttbar{test}{6}{7} \\
  \ganttmilestone{ship}{7}
\end{ganttchart}
```

### Bar chart and line chart

```org
* Charts
\begin{tikzpicture}
  \begin{axis}[name=bars, ybar, width=70mm, height=55mm, bar width=7mm,
    xmin=0.4, xmax=3.6, ymin=0, xtick={1,2,3},
    xticklabels={lua,clojure,python}, ylabel={ms}, axis lines=left]
    \addplot[fill=violet] coordinates {(1,1) (2,7) (3,25)};
  \end{axis}
  \begin{axis}[at={(bars.east)}, anchor=west, xshift=18mm, width=70mm,
    height=55mm, xlabel={$\rho$}, ylabel={$W$}, axis lines=left]
    \addplot[domain=0:0.9, samples=60, magenta, line width=1.6pt] {1/(1-x)};
  \end{axis}
\end{tikzpicture}
```

### Pie chart

```org
* Where the time goes
\begin{tikzpicture}
  \pie[color={violet!80, teal!80, orange!80}, radius=2.2]
    {55/database, 30/network, 15/code}
\end{tikzpicture}
```

### Commutative diagram

```org
* Commutative diagram
\begin{tikzcd}[column sep=large]
  \text{Org} \arrow[r, "parse"] \arrow[d, "edit"'] & \text{slides} \arrow[d, "draw"] \\
  \text{git} \arrow[r, "clone"'] & \text{talk}
\end{tikzcd}
```

### Electric circuit

```org
* Circuit
\begin{circuitikz}
  \draw (0,0) to[V, v=$V$] (0,3) to[R=$R$] (4,3) to[C=$C$] (4,0) -- (0,0);
\end{circuitikz}
```

### Anything else

Any TikZ works inside `tikzpicture`: mind maps, plots of functions, annotated drawings. For a
picture with its own colors and background, build it yourself from
[these templates](docs/diagrams) and link it as a picture.

## Pictures

```org
* A picture
[[file:images/flow.png]]
```

- The link is alone on its line. A description is allowed: `[[file:a.png][the flow]]`.
- `png`, `jpg`, `jpeg`, `gif` and `webp`. No `svg` or `pdf`: convert them first.
- The path is relative to the deck, absolute, or starts with `~`. Web addresses do not work.
- It is shrunk to fit, at most 60 % of the slide's height. Alone on its slide, it is centered.
- Without a terminal that shows pictures, the slide shows its file name.

## Fitting a slide

A slide longer than the window is cut into pages under the same title: `n` turns to the next page
and `p` back, and the footer shows `▤ 1/2`. A page ends between things, never inside a code block
or a table, so a slide you cut yourself, at a blank line, a list item or a `**` subheading, reads
best. One thing taller than the window (a very long code block) stays whole and scrolls, and the
footer shows `↓`. A page is still a lot to read: plan for a slide to fit.

To cut a slide yourself, where it suits what you say, whatever the room, write `# SPLIT` on a line
of its own. The slide goes on in a new page from there, under the same title, and the line shows
nothing. `n` turns the page, as it does for a page cut by size. `# SPLIT` is an Org comment, so
Org takes it anywhere; `#+SPLIT` works too, but two `#+WORD` lines in a row (it beside a `#+PAUSE`)
make nvim-orgmode lose the headlines under them.

```org
* Three reasons
- speed
- cost
# SPLIT
- risk
- schedule
```

| It takes | Rows |
|---|---|
| a large title and the room around it | 5 |
| a large heading (`**`) | 2 |
| a line of text, a list item | 1 |
| a table of *n* rows of data and *r* rules | *n* + *r* + 2 (the borders) |
| a code block of *n* lines | *n* + 3 |
| its output of *m* lines | *m* + 1 |
| a formula on its own | 1 to 4 |
| a diagram | up to 65 % of the window |

A 30 row terminal, which is about what a large font gives on a projector, leaves **about 20 rows
under the title**. The slide is 100 columns wide by default: keep code under 80 and tables under
90.

Rules of thumb: one idea per slide, at most five bullets, one code block or one diagram, and
split what does not fit into two slides instead of shrinking it.

## What does not render

| In the file | On the slide | Instead |
|---|---|---|
| footnotes, macros `{{{…}}}` | as written, or nothing | write the text in place |
| a link's target, to click | the text only; the address is hidden | put the address in the notes, or write it as the text |
| `#+INCLUDE` options other than `src`, `example`, `quote` and `:lines` | the file's lines as Org | include a part that is ready |
| math in a title, heading, table or block | its source | put it in a sentence or on its own |
| two columns | not supported | a table, or two slides |
| animations, transitions, backgrounds | not supported | steps with `#+PAUSE` |

## Splitting a deck

```org
#+TITLE: A long talk

#+INCLUDE: "parts/intro.org"
#+INCLUDE: "parts/results.org"

* Code from a file
#+INCLUDE: "src/add.lua" src lua :lines "1-6"
```

`#+INCLUDE: "file"` is replaced by the file's lines: its headlines are slides, in place. With
`src lua`, `example` or `quote` the file goes inside such a block instead, and `:lines "5-10"`
takes lines 5 to 9 (the last one is left out, as in Org). A path is relative to the file that
names it, `~` and absolute paths work, and includes can nest up to five deep. A file that is not
there, or that includes itself, shows a line saying so. An include shown inside a block is text.

The slides are rebuilt when the deck is saved, not when an included file is: after changing a
part, save the deck too. `e` on a slide from an included file goes to its `#+INCLUDE:` line.

## Presenting

| Key | Does |
|---|---|
| `n` / `p` | next / previous step or slide |
| `5G`, `gg`, `G`, `o` | slide 5, first, last, pick by title |
| `Tab`, `r`, `R` | next block, run it, clear the output |
| `N`, `T` | speaker notes, large or text titles |
| `e`, `?`, `q` | edit this slide, list the keys, end |

Saving the file rebuilds the open presentation. The deck can set things for itself:
`#+LATEX_HEADER:` lines, `#+STARTUP: nolatexpreview` to keep formulas as text,
`#+STARTUP: steplists` (or `nosteplists`) for lists one item at a time, and `#+DURATION:` for the
footer's clock. If a slide looks plainer than it should, `:checkhealth org-present` says which
program or plugin is missing.

## For AI agents

When asked to write or change a deck:

1. **Output plain Org** in one `.org` file. No Markdown inside it: `**bold**`, `` `code` `` and
   ` ``` ` fences do not work. Bold is `*bold*`, code is `~code~`, a block is `#+begin_src`.
2. **Start with** `#+TITLE`, then one `*` headline per slide. A line starting with `**` is a
   heading, never bold text.
3. **Use only what this file shows.** Anything else is likely to appear as raw text.
4. **Respect the room**: see [Fitting a slide](#fitting-a-slide). When in doubt, add a slide.
5. **Make code blocks self-contained**, with `print`, finishing in a few seconds, without network
   access, secrets or changes to the machine. The presenter runs them live.
6. **Put what is said, not shown**, in `:NOTES:`.
7. **Pictures must exist.** Link only files that are there, relative to the deck.
8. **Diagrams**: copy the closest example, keep its `#+LATEX_HEADER` line at the top of the file,
   and keep node labels short. Check one by compiling it with `pdflatex` if you can.
9. **Reveal on purpose**: put `#+PAUSE` where the speaker should stop, or `#+STARTUP: steplists`
   at the top for lists shown an item at a time. Light code with `:hl` instead of showing the
   same block twice.
10. **Links and symbols are for reading**: a link is not clickable, so write what the audience
    should see. Use `\alpha`, `H_{2}O` or `m^{2}` for a symbol, and math (`$…$`) for anything bigger.
11. **Do not write a note to yourself in the slide**: put it in a `#+begin_comment` block, which is
    not shown, or in `:NOTES:` if the speaker should see it.

Before handing over, check that:

- [ ] every `#+begin_…` has its `#+end_…`, and every `:NOTES:` its `:END:`
- [ ] every `\begin{…}` has its `\end{…}`, and starts at the beginning of a line
- [ ] no slide is only a title, unless it is meant to be a section break
- [ ] no formula is inside a title, heading, table or block
- [ ] every code block was run and prints what the text around it says
- [ ] every `#+INCLUDE:` file exists, and no file includes itself
- [ ] a table's cookie row (`<l>`, `<r>`, `<c>`) holds nothing else
