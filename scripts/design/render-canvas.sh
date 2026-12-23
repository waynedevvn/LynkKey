#!/bin/zsh
# Renders the design canvas artboards to PNG and copies their sources into docs/canvas/,
# so the approved design can be read without access to the canvas on claude.ai.
# Side effects: builds, network, writes repo files (also rewrites <dir>/project/canvas.json when a page board is not its frame height)
#
# Usage: scripts/design/render-canvas.sh --input DIR [--out DIR]
#   --input DIR  a local copy of the canvas files: <dir>/project/*.dc.html, <dir>/project/canvas.json
#                and <dir>/artifact-type/dc-runtime.js. Claude saves them with the Artifact tool
#                (action "read" with `paths`); there is no other way to download them. Images an
#                artboard shows from the canvas uploads (src="/_blob/<id>") go in <dir>/_blob/, saved
#                with the Artifact tool (action "read", path <id>, which names the file <id>.<ext>).
#   --out DIR    write the snapshot to <folder> instead of docs/canvas/ (to try a render without
#                touching the repo). The folder must be missing, empty or an earlier snapshot.
#   -h, --help   print this text
#   Environment: LYNKKEY_CANVAS_TRACE=1 prints every DevTools step with its board and time to stderr,
#                to see where a run hangs.
#
# Renders every artboard on every canvas page except "archive" with one
# headless Chrome for the whole run (CanvasRender.swift drives it over the DevTools pipe):
# no window is shown and the keyboard focus stays where it is. macOS lists that Chrome as a
# foreground app for a few hundredths of a second while it starts, before Chrome declares
# itself a background process, so its Dock icon can flash once at the start. Chrome runs on
# a profile of its own under build/canvas/, never the user's.
# The canvas runtime (dc-runtime.js) is the canvas publisher's code: it is opened from
# build/canvas/ as a file:// page for the render only and never copied into the repo.
# A page board ("expand": "fill") is captured at the height of its content, not of its frame,
# so a longer text is never cut off. When that height differs from the frame, the new height
# goes into the snapshot's canvas.json and into <dir>/project/canvas.json, the rows below its row
# move by as much as that row's bottom edge moved (CanvasIndex.swift, resize), and the script
# says so: publish that file to the canvas (docs/canvas/CLAUDE.md) so the frames match the snapshot.
# Writes <name>.png, src/<name>.dc.html, canvas.json and README.md (index by section) into
# the output folder. The old snapshot is replaced only after every board rendered; when a
# board fails or the run is interrupted it stays as it was. build/canvas/ and the Chrome
# this script started are removed on every exit.
# Needs network for the web fonts: a resource that does not load is reported per board and
# the run goes on, so read the warnings before committing the pictures.
# Exit status: 0 done; 1 a board failed to render or Chrome is missing (the output folder stays as it
# was); 2 a bad call (unknown argument, no --input, DIR is not a canvas copy, the output folder
# holds something that is not a snapshot).
set -euo pipefail
ROOT="${0:A:h:h:h}"
source "$ROOT/scripts/lib/log.sh"
source "$ROOT/scripts/lib/args.sh"
source "$ROOT/scripts/lib/swift-tool.sh"
source "$ROOT/scripts/lib/wait.sh"

SRC=""
OUT="$ROOT/docs/canvas"
while (( $# )); do
  case $1 in
    --input)   arg_value "$@"; SRC=${2:A}; shift 2 ;;
    --out)     arg_value "$@"; OUT=${2:a}; shift 2 ;;
    -h|--help) arg_help ;;
    *)         arg_unknown "$1" ;;
  esac
done
[[ -n $SRC ]] || arg_missing "cần --input DIR (thư mục chứa bản sao của canvas)"
[[ -f "$SRC/project/canvas.json" && -f "$SRC/artifact-type/dc-runtime.js" ]] \
  || arg_missing "$SRC cần có project/canvas.json và artifact-type/dc-runtime.js (xem đầu script)"
# The output folder is deleted before the new snapshot moves in: only ever a snapshot.
[[ ! -e $OUT || -f $OUT/canvas.json || ( -d $OUT && -z "$(ls -A "$OUT")" ) ]] \
  || arg_missing "$OUT đã có nội dung không phải bản chụp canvas; chọn thư mục khác."
CHROME="/Applications/Google Chrome.app/Contents/MacOS/Google Chrome"
[[ -x "$CHROME" ]] || log_die "Không thấy Google Chrome ở /Applications."

WORK="$ROOT/build/canvas"
PROFILE="$WORK/profile"

# Stops the Chrome this run started, if it is still there, then removes the work folder.
# The pid comes from a file, so the process is checked to be that Chrome (its command line
# names this run's profile) before it is signalled.
cleanup() {
  local pid=""
  [[ -f $WORK/chrome.pid ]] && pid=$(< "$WORK/chrome.pid")
  if [[ $pid == <-> && "$(ps -o command= -p "$pid" 2>/dev/null)" == *"--user-data-dir=$PROFILE"* ]]; then
    kill "$pid" 2>/dev/null
    wait_until -i 0.1 5 process_gone "$pid" || kill -9 "$pid" 2>/dev/null
  fi
  rm -rf "$WORK"
}
trap cleanup EXIT
trap 'exit 130' INT
trap 'exit 143' TERM HUP

rm -rf "$WORK"; mkdir -p "$WORK/project" "$PROFILE" "$WORK/out/src"
cp "$SRC"/project/*.dc.html "$SRC/project/canvas.json" "$WORK/project/"
# Canvas uploads live only on claude.ai: the render copy points /_blob/<id> at the saved files.
if [[ -d $SRC/_blob ]]; then
  mkdir -p "$WORK/project/_blob"
  for upload in "$SRC"/_blob/*(N.); do cp "$upload" "$WORK/project/_blob/${${upload:t}%%.*}"; done
  sed -i "" "s|\"/_blob/|\"./_blob/|g" "$WORK"/project/*.dc.html
fi
cp "$SRC/artifact-type/dc-runtime.js" "$WORK/project/support.js"

INDEX=$(lynkkey_swift_tool canvas-index "${0:A:h}/CanvasIndex.swift") || exit 1
RENDER=$(lynkkey_swift_tool canvas-render "${0:A:h}/CanvasRender.swift") || exit 1

# name<TAB>width<TAB>height<TAB>kind for the boards outside the "archive" page, in canvas order.
"$INDEX" boards "$WORK/project/canvas.json" > "$WORK/boards.tsv"
count=$(wc -l < "$WORK/boards.tsv" | tr -d ' ')
(( count > 0 )) || log_die "canvas.json không có artboard nào ngoài trang archive."
while IFS=$'\t' read -r name w h kind; do
  [[ -f $WORK/project/$name ]] || log_die "canvas.json có $name nhưng thư mục không có file đó."
done < "$WORK/boards.tsv"

log_step "Chụp $count artboard bằng một Chrome chạy ẩn"
failed=0 warned=0
resized=()  # name height, for the page boards whose content is not their frame height
# Lines from canvas-render: ok/warn/resize/fail, then the board, then the details.
"$RENDER" "$CHROME" "$PROFILE" "$WORK/project" "$WORK/out" "$WORK/chrome.pid" < "$WORK/boards.tsv" \
  | while IFS=$'\t' read -r kind name a b; do
      case $kind in
        ok)   cp "$SRC/project/$name" "$WORK/out/src/"; log_detail "$name (${a}×${b})" ;;
        warn) log_warn "$name: $a"; warned=1 ;;
        resize) resized+=("$name" "$a") ;;
        fail) log_warn "Không chụp được $name: $a"; failed=1 ;;
      esac
    done || failed=1
(( failed == 0 )) || log_die "Có artboard không chụp được (xem trên); $OUT giữ nguyên."
(( warned == 0 )) || log_hint "Ảnh của các artboard trên có thể thiếu phông hoặc hình; kiểm lại mạng rồi chạy lại."

if (( ${#resized} )); then
  for name h in "${resized[@]}"; do
    log_detail "$name: khung trên canvas thành $h px cho vừa nội dung"
    (( h <= 8000 )) || log_warn "$name cao $h px, quá giới hạn 8000 px của canvas: tách artboard ở ranh giới một mục (docs/canvas/CLAUDE.md)."
  done
  frames=$("$INDEX" resize "$WORK/project/canvas.json" "${resized[@]}") || exit 1
  jq --argjson frames "$frames" '.boards |= with_entries(
      if $frames[.key] then .value += $frames[.key] else . end)' \
    "$WORK/project/canvas.json" > "$WORK/canvas.json"
  mv "$WORK/canvas.json" "$WORK/project/canvas.json"
  cp "$WORK/project/canvas.json" "$SRC/project/canvas.json"
  log_hint "Publish $SRC/project/canvas.json lên canvas để khung khớp bản chụp (docs/canvas/CLAUDE.md)."
fi
cp "$WORK/project/canvas.json" "$WORK/out/"
"$INDEX" readme "$WORK/project/canvas.json" > "$WORK/out/README.md"
rm -rf "$OUT"; mkdir -p "${OUT:h}"; mv "$WORK/out" "$OUT"
log_ok "Xong: $OUT"
log_done
