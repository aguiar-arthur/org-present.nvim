# Records docs/demo.gif with vhs (https://github.com/charmbracelet/vhs).
# The "Demo" workflow runs it; locally, put nvim-orgmode and dracula.nvim in
# .demo/ first, then run from the repository root: vhs docs/demo.tape

Output docs/demo.gif
Require nvim

Set Shell bash
Set FontSize 18
Set Width 1280
Set Height 800
Set Padding 12
Set Theme "Dracula"
Set TypingSpeed 60ms

Hide
Type "nvim -u docs/demo.lua docs/demo.org" Enter
Sleep 3s
Type ":OrgPresent" Enter
Sleep 1s
Show

Sleep 2.5s
Screenshot docs/shots/cover.png
Type "n"
Sleep 2s
Type "n"
Sleep 1.5s
Type "N"
Sleep 2s
Screenshot docs/shots/notes.png
Sleep 500ms
Type "N"
Type "n"
Sleep 1.5s
Tab
Sleep 700ms
Type "r"
Sleep 1.5s
Tab
Sleep 700ms
Type "r"
Sleep 2s
Screenshot docs/shots/code.png
Sleep 500ms
Type "n"
Sleep 2.5s
Screenshot docs/shots/lists.png
Type "n"
Sleep 1s
Type "n"
Sleep 1s
Type "n"
Sleep 2s
Screenshot docs/shots/quote.png
Type "?"
Sleep 2s
Screenshot docs/shots/keys.png
Sleep 500ms
Type "q"
Sleep 500ms
Type "3G"
Sleep 1s
Tab
Type "r"
Sleep 500ms
Type ":set background=light | colorscheme default" Enter
Sleep 2.5s
Screenshot docs/shots/light.png
Sleep 1s
