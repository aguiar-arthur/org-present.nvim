# Troubleshooting and FAQ

Back to the [README](../README.md).

## Troubleshooting

| What you see | What to do |
|---|---|
| Anything missing or plain | `:checkhealth org-present` lists what is found and what each missing piece costs |
| Titles are text | check [Dependencies](../README.md#dependencies) and [Terminals](../README.md#terminals); `T` warns when something is missing |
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
