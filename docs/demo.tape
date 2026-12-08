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
Type "n"
Sleep 2.5s
Type "n"
Sleep 2s
Type "N"
Sleep 2.5s
Type "N"
Type "n"
Sleep 1.5s
Type "/print" Enter
Sleep 500ms
Type "r"
Sleep 1.5s
Type "/echo" Enter
Sleep 500ms
Type "r"
Sleep 2.5s
Type "n"
Sleep 3s
Type "?"
Sleep 3s
Type "q"
Sleep 1s
Type "gg"
Sleep 2s
