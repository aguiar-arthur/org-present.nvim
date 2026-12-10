#!/bin/bash
# Records docs/demo-ghostty.gif: docs/demo.org presented in a real Ghostty,
# where large titles and pictures show (vhs records in a browser terminal that
# shows neither). It opens a Ghostty window, sends the keys to Neovim through
# its socket, takes a still of the window after each one and puts the stills
# together with ImageMagick, each shown for its own time.
#
# macOS only. Needs Ghostty, ImageMagick (magick), swiftc (the Xcode command
# line tools), nvim-orgmode, dracula.nvim and snacks.nvim in .demo/ (as for
# docs/demo.tape), and the Screen Recording permission for the terminal that
# runs it. From the repository root:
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

cat >"$tmp/nvim.sh" <<EOF
#!/bin/bash
cd $(printf %q "$root")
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
    'luaeval("package.loaded[\"snacks\"] ~= nil and require(\"org-present.lettering\").ready() and require(\"org-present.lettering\").font(vim.env.ORG_PRESENT_FONT) ~= nil")' 2>/dev/null || true)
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
# shot SECONDS HUNDREDTHS: wait for the slide to settle, then take a still
# that the GIF shows for HUNDREDTHS of a second.
shot() {
  sleep "$1"
  n=$((n + 1))
  local f
  f=$(printf '%s/%03d.png' "$frames" "$n")
  screencapture -x -o -l "$win" "$f"
  echo "$2 $f" >>"$frames/list"
}

send ':OrgPresent<CR>'
sleep 6 # every slide's large titles and formulas are made now
shot 0.5 250                          # the cover
send 'n'; shot 1.2 200                # every headline is a slide
send 'n'; shot 0.8 150                # its next step
send 'N'; shot 0.8 250                # speaker notes
send 'N'; send 'n'; shot 1.2 150      # code
send '<Tab>'; send 'r'; shot 2 200    # lua, run
send '<Tab>'; send 'r'; shot 2 250    # bash, run
send 'n'; shot 1.2 250                # headings, lists and tables
send '?'; shot 1 200                  # every key (on a short title: a popup cuts a picture)
send 'q'
send 'n'; shot 1.2 120                # quotes and steps
send 'n'; shot 0.8 120
send 'n'; shot 0.8 200
send 'n'; shot 1.5 250                # a picture
send 'n'; shot 2 300                  # math, in a line and on its own rows
send 'n'; shot 1.2 250                # a long title, broken into lines
send 'T'; shot 1.2 200                # titles as text
send 'T'; shot 1.5 150                # and large again
send '3G'; sleep 1; send '<Tab>'; send 'r'; shot 2 120
send ':set background=light | colorscheme default<CR>'; shot 5 300 # titles made again, light

# Without the window's title bar (34 points, in pixels of this screen), on
# the slide's background, 1100 wide, with one palette for every frame: a
# palette per frame mixes colors between them.
bar=$(magick identify -format "%[fx:round(34*w/$points)]" "$frames/001.png" 2>/dev/null)
mkdir "$tmp/small"
args=()
while read -r delay f; do
  small=$tmp/small/$(basename "$f")
  magick "$f" -background '#282a35' -alpha remove -alpha off \
    -gravity north -chop "0x$bar" +repage -resize 1100x "$small" 2>/dev/null
  args+=(-delay "$delay" "$small")
done <"$frames/list"
magick "$tmp"/small/*.png -append -dither None -colors 256 -unique-colors "$tmp/palette.png"
magick "${args[@]}" -dither None -remap "$tmp/palette.png" -loop 0 \
  -layers OptimizeTransparency "$out"
# The README's stills are frames of the GIF: number from 0, then name.
magick "$out" -coalesce "$tmp/still-%d.png"
for still in 0:cover 3:notes 6:code 7:lists 12:picture 13:math 18:light; do
  magick "$tmp/still-${still%:*}.png" "docs/shots/slide-${still#*:}.png"
done
echo "record-ghostty: $n frames in $out"
