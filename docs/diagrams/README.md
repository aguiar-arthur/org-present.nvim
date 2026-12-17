# Diagrams in your own colors

A diagram written in a slide takes your theme's text color on a clear background (see the [README](../../README.md#diagrams-and-charts-with-latex)). To choose the colors yourself, build the picture and link it. These six start from a
template, already in Dracula's colors:

![Six diagrams in Dracula colors: a flowchart, a sequence diagram, a state machine, a bar chart, a tree and a Gantt chart](overview.png)

Copy [`flowchart.tex`](flowchart.tex), [`sequence.tex`](sequence.tex),
[`state.tex`](state.tex), [`bars.tex`](bars.tex),
[`tree.tex`](tree.tex) or [`gantt.tex`](gantt.tex), with
[`colors.tex`](colors.tex), beside your deck, edit it, and:

```sh
pdflatex flowchart.tex
magick -density 220 flowchart.pdf -background '#282A36' -alpha remove -alpha off flowchart.png
```

```org
[[file:flowchart.png]]
```

`#282A36` is Dracula's background: use your color scheme's, here and in `colors.tex`.
