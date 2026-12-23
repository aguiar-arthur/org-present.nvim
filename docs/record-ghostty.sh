#!/bin/bash
# Records docs/demo-ghostty.gif, docs/demo.mp4 and docs/shots/: docs/demo.org
# presented in a real Ghostty, where large titles, pictures and diagrams show.
# It opens a Ghostty window, sends the keys to Neovim through its socket, takes
# a still of the window after each one and puts the stills together, each shown
# for its own time, as a GIF and as a video.
#
# macOS only. Needs Ghostty, ImageMagick (magick), swiftc (the Xcode command
# line tools), nvim-orgmode, dracula.nvim and snacks.nvim in .demo/ (clones or
# links), and the Screen Recording permission for the terminal that runs it.
# From the repository root:
#
#   docs/record-ghostty.sh
#   TITLE_FONT="JetBrains Mono:bold" docs/record-ghostty.sh
set -euo pipefail

cd "$(dirname "$0")/.."
root=$(pwd)
out=docs/demo-ghostty.gif
font=${TITLE_FONT:-"JetBrainsMono Nerd Font:bold"}
title=org-present-recording

tmp=$(mktemp -d)
sock=$tmp/nvim.sock
send() { nvim --server "$sock" --remote-send "$1"; }
finish() {
  [ -S "$sock" ] && nvim --server "$sock" --remote-send '<Esc>:qa!<CR>' 2>/dev/null || true
  rm -rf "$tmp"
}
trap finish EXIT

for tool in magick swiftc nvim; do
  command -v "$tool" >/dev/null || {
    echo "record-ghostty: $tool is missing" >&2
    exit 1
  }
done
[ -d /Applications/Ghostty.app ] || {
  echo "record-ghostty: Ghostty is missing" >&2
  exit 1
}

# screencapture takes a window by its number, which only CoreGraphics tells,
# with the window's width in points.
cat >"$tmp/window.swift" <<'EOF'
import CoreGraphics
let title = CommandLine.arguments[1]
let windows = CGWindowListCopyWindowInfo([.optionOnScreenOnly], kCGNullWindowID) as! [[String: Any]]
for w in windows where (w[kCGWindowOwnerName as String] as? String ?? "").contains("Ghostty")
  && (w[kCGWindowName as String] as? String ?? "") == title {
  let bounds = w[kCGWindowBounds as String] as! [String: Any]
  print(w[kCGWindowNumber as String]!, bounds["Width"]!)
}
EOF
swiftc -O "$tmp/window.swift" -o "$tmp/window"

# A cache of its own, so every picture is made afresh and its end can be seen.
cat >"$tmp/nvim.sh" <<EOF
#!/bin/bash
cd $(printf %q "$root")
export PATH=$(printf %q "$PATH:/Library/TeX/texbin")
export XDG_CACHE_HOME=$(printf %q "$tmp/cache")
export ORG_PRESENT_FONT=$(printf %q "$font")
exec nvim --listen $(printf %q "$sock") -u docs/demo.lua \\
  -c 'lua require("org-present").setup({ width = 96, title_font = vim.env.ORG_PRESENT_FONT })' \\
  docs/demo.org
EOF
chmod +x "$tmp/nvim.sh"

open -na Ghostty --args \
  --window-save-state=never --auto-update=off \
  --title="$title" --window-width=110 --window-height=34 \
  --window-position-x=60 --window-position-y=60 -e "$tmp/nvim.sh"

win=""
points=""
for _ in $(seq 1 50); do
  [ -S "$sock" ] && read -r win points < <("$tmp/window" "$title" | head -1) || true
  [ -n "$win" ] && break
  sleep 0.2
done
[ -n "$win" ] || {
  echo "record-ghostty: no Ghostty window titled $title (Screen Recording permission?)" >&2
  exit 1
}

# The socket is there before docs/demo.lua has run: ask until it has.
ready=""
for _ in $(seq 1 25); do
  ready=$(nvim --server "$sock" --remote-expr \
    'luaeval("package.loaded[\"snacks\"] ~= nil and require(\"org-present.machine.images\").ready() and require(\"org-present.machine.inscribe\").font(vim.env.ORG_PRESENT_FONT) ~= nil")' 2>/dev/null || true)
  [ "$ready" = "true" ] && break
  sleep 0.2
done
[ "$ready" = "true" ] || {
  echo "record-ghostty: no large titles here (snacks.nvim in .demo/? font \"$font\"?)" >&2
  exit 1
}

frames=$tmp/frames
mkdir "$frames"
n=0
# shot SECONDS HUNDREDTHS [NAME]: wait for the slide to settle, then take a
# still that is shown for HUNDREDTHS of a second. A named one is also kept as
# docs/shots/slide-NAME.png, for the README.
shot() {
  sleep "$1"
  n=$((n + 1))
  local f
  f=$(printf '%s/%03d.png' "$frames" "$n")
  screencapture -x -o -l "$win" "$f"
  echo "$2 $f" >>"$frames/list"
  [ -z "${3:-}" ] || echo "$3 $(basename "$f")" >>"$frames/stills"
}

# Until no new picture has been made for a few seconds: the large titles,
# formulas and diagrams are all drawn when a presentation starts.
settle() {
  local before=-1 now=0 still=0
  for _ in $(seq 1 120); do
    now=$(find "$tmp/cache/nvim/org-present" -type f 2>/dev/null | wc -l)
    if [ "$now" = "$before" ]; then still=$((still + 1)); else still=0; fi
    [ "$still" -ge 6 ] && return
    before=$now
    sleep 0.7
  done
}

send ':OrgPresent<CR>'
settle
send 'p'; send 'gg'
shot 1 150 cover
send 'n'; shot 0.9 150 text           # titles, subtitles and text
send 'N'; shot 0.6 140 notes          # speaker notes
send 'N'; send 'n'; shot 0.9 140 lists
send 'n'; shot 1 150 tables          # tables, links and symbols
send '?'; shot 0.8 130                # every key
send 'q'
send 'n'; shot 1 150 tasks           # a task's state
send 'n'; shot 1 150 pages           # a slide in pages
send 'n'; shot 1 150                 # the next page
send 'n'; shot 0.8 60                 # a slide in steps
send 'n'; shot 0.5 60
send 'n'; shot 0.5 100
send 'n'; shot 0.9 80                 # code
send '<Tab>'; send 'r'; shot 0.5 80
send '<Tab>'; send 'r'; shot 0.3 40   # while it runs
shot 0.4 40
shot 0.4 40
shot 1.5 140 code
send 'n'; shot 0.9 90                 # code, a group of lines at a time
send 'n'; shot 0.9 90 lines
send 'n'; shot 0.9 90
send 'n'; shot 0.9 70                 # other languages
send '<Tab>'; send 'r'; shot 0.4 40
shot 0.4 40
shot 1.6 80
send '<Tab>'; send 'r'; shot 1 130
send 'n'; shot 1 180 inline-math
send 'n'; shot 1 180 math
send 'n'; shot 1 180 diagram          # a flowchart
send 'n'; shot 0.9 130                # a state machine
send 'n'; shot 0.9 130 sequence
send 'n'; shot 0.9 150 chart
send 'n'; shot 0.9 140                # a tree and a commutative diagram
send 'n'; shot 0.9 140 gantt
send 'n'; shot 1.2 140 picture
send 'n'; shot 0.9 140                # a long title
send 'T'; shot 0.9 120                # titles as text
send 'T'; shot 0.9 80
send 'n'; shot 0.9 100
send 'o'; shot 1.2 160                # pick a slide
send '<Esc>'; send '<Esc>'
send '13G'; shot 1 100
send 'e'; shot 1 180                  # the file the slides come from
send ':OrgPresent<CR>'; shot 2 90
send '8G'; sleep 1; send '<Tab>'; send 'r'; shot 1 90
send ':set background=light | colorscheme default<CR>'
sleep 2
settle
shot 1.5 220 light

# Without the window's title bar (34 points, in pixels of this screen), on
# the slide's background, 1100 wide, with one palette for every frame of the
# GIF: a palette per frame mixes colors between them.
bar=$(magick identify -format "%[fx:round(34*w/$points)]" "$frames/001.png" 2>/dev/null)
mkdir "$tmp/small"
args=()
while read -r delay f; do
  small=$tmp/small/$(basename "$f")
  magick "$f" -background '#282a35' -alpha remove -alpha off \
    -gravity north -chop "0x$bar" +repage -resize 1100x "$small" 2>/dev/null
  args+=(-delay "$delay" "$small")
  echo "$delay $small" >>"$tmp/video.list"
done <"$frames/list"
magick "$tmp"/small/*.png -append -dither None -colors 256 -unique-colors "$tmp/palette.png"
magick "${args[@]}" -dither None -remap "$tmp/palette.png" -loop 0 \
  -layers OptimizeTransparency "$out"
rm -f docs/shots/slide-*.png
while read -r name f; do
  magick "$tmp/small/$f" -strip -colors 256 "docs/shots/slide-$name.png"
done <"$frames/stills"
swiftc -O docs/video.swift -o "$tmp/video"
"$tmp/video" "$tmp/video.list" docs/demo.mp4
echo "record-ghostty: $n frames in $out"
