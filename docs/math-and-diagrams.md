# Math and diagrams

Formulas and diagrams written in a deck, drawn as pictures. Back to the [README](../README.md).

## Math, in a line and on its own

<table>
  <tr>
    <td><img src="shots/slide-inline-math.png" alt="Formulas inside sentences and list items"></td>
    <td><img src="shots/slide-math.png" alt="An integral, aligned equations, a matrix and a definition by cases"></td>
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

## Diagrams and charts, with LaTeX

Write one in the deck, and it is drawn like a formula:

<table>
  <tr>
    <td><img src="shots/slide-diagram.png" alt="A flowchart from a file to large or text titles"></td>
    <td><img src="shots/slide-sequence.png" alt="A sequence diagram between you, Neovim and a program"></td>
  </tr>
  <tr>
    <td align="center">Flowcharts</td>
    <td align="center">Sequence diagrams</td>
  </tr>
</table>
<table>
  <tr>
    <td><img src="shots/slide-chart.png" alt="A bar chart beside a line chart"></td>
    <td><img src="shots/slide-gantt.png" alt="A Gantt chart of the week before a talk"></td>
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

**With colors of your own**, build the picture yourself and link it: [`diagrams`](diagrams)
has six templates (flowchart, sequence, state, bars, tree, Gantt) already in Dracula's colors, and the
commands that turn one into a picture.
