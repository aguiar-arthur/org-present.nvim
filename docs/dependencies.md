# Every plugin, program and TeX package

What org-present.nvim uses and what each piece is for. The [README](../README.md#dependencies) has the short version: nothing is needed to start, and each piece adds one thing.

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
