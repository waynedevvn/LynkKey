#!/bin/zsh
# Types lines into the user's own Ghostty window (their real shell and configuration) and records what the shell's line editor ended with.
# Side effects: builds, takes the screen, changes input source
#
# Usage: scripts/research/terminal-underline/real-shell.sh --source ID --label TEXT --keys LINE [--keys LINE]... [--dry-run]
#   --source ID    input source to type with (Lynk Key: com.waynedevvn.lynkkey.inputmethod.LynkKey.vi;
#                  Apple's Telex: com.apple.inputmethod.VietnameseIM.VietnameseTelex), switched
#                  to with macOS's "Select next source in Input menu" shortcut once Ghostty is
#                  in front, as the user does (scripts/lib/source-shortcut.sh); the source that
#                  was selected before is selected again at the end
#   --label TEXT   prefix of each recorded line (lynkkey, apple)
#   --keys LINE    keys of one line, typed 120 ms apart as CGEvents (KeySender.swift syntax: ⌫
#                  sends Delete); repeat the flag for more lines. With Apple's Telex, end each
#                  line with a space: Telex keeps the last word as marked text, and the paste that
#                  closes the line is lost.
#   --dry-run      print what the run would type, type nothing (exit 0)
# A call with no argument prints this plan and exits 2; --source, --label and at least one --keys
# are all required (exit 2 otherwise): the run takes the screen and switches the input source.
#
# Needs a Ghostty window at an idle zsh prompt. Each line: pastes ` print -r -- "<label>|`
# (pasted text does not go through the input method), types the keys, pastes
# `" >> <out>` and presses Return, so <out> holds exactly the line zsh accepted (DEL
# already applied by zle). The leading space keeps it out of the history when
# hist_ignore_space is set (oh-my-zsh sets it). Bringing Ghostty to the front is an
# activation of the input method, as when the user switches to it.
# Output: build/terminal-underline/real-shell-<time>.txt, one file per run, with one line per
# --keys. The run counts the lines that reached the file. The clipboard and the input source are
# put back at the end. Exit status: 0 every line reached the file; 2 a bad call or a tool that did
# not build; 3 Ghostty left the front (stopped); 4 the source did not switch; 5 no line, or fewer
# lines than --keys, reached the file (no result for the others); 6 the clipboard or the input
# source could not be put back (named; wins over every other code).
# Measured with it: docs/internal/research/GhosttyInput.md section 2 (underline).
set -uo pipefail
ROOT="${0:A:h:h:h:h}"
source $ROOT/scripts/lib/log.sh
source $ROOT/scripts/lib/swift-tool.sh
source $ROOT/scripts/lib/args.sh
source $ROOT/scripts/lib/wait.sh
source $ROOT/scripts/lib/source-shortcut.sh

WANT="" LABEL="" KEYS_LINES=() DRY_RUN=0
plan() {
  log_step "Gõ vào cửa sổ Ghostty của người dùng: ${#KEYS_LINES} dòng, nguồn ${WANT:-(chưa có --source)}, nhãn ${LABEL:-(chưa có --label)}"
  local k
  for k in $KEYS_LINES; do log_detail "phím: $k"; done
  log_detail "chiếm màn hình, chuyển nguồn đầu vào (trả lại ở cuối), dán vào dấu nhắc zsh đang rảnh"
}
if (( $# == 0 )); then
  plan
  arg_missing "Chưa có gì để chạy: thêm --source ID --label TEXT --keys LINE (hoặc --dry-run để chỉ xem kế hoạch)"
fi
while (( $# )); do
  case "$1" in
    --source) arg_value "$@"; WANT=$2; shift 2 ;;
    --label) arg_value "$@"; LABEL=$2; shift 2 ;;
    --keys) arg_value "$@"; KEYS_LINES+=("$2"); shift 2 ;;
    --dry-run) DRY_RUN=1; shift ;;
    -h|--help) arg_help ;;
    *) arg_unknown "$1" ;;
  esac
done
[[ -n $WANT ]] || arg_missing "Thiếu --source ID"
[[ -n $LABEL ]] || arg_missing "Thiếu --label TEXT"
(( ${#KEYS_LINES} )) || arg_missing "Thiếu --keys LINE (ít nhất một dòng)"
if (( DRY_RUN )); then plan; log_done "kế hoạch, không chạy gì"; exit 0; fi

CLIP="$(lynkkey_swift_tool clipboard $ROOT/scripts/lib/Clipboard.swift)" || exit 2
INPUT_SOURCE="$(lynkkey_swift_tool input-source $ROOT/scripts/lib/InputSource.swift)" || exit 2
KS="$(lynkkey_swift_tool key-sender $ROOT/scripts/lib/KeySender.swift)" || exit 2

OUT=$ROOT/build/terminal-underline/real-shell-$(date +%Y%m%d-%H%M%S).txt; mkdir -p ${OUT:h}
ORIGINAL_SOURCE="$($INPUT_SOURCE current)" || exit 2
SAVED=$(mktemp -t lynkkey-clip)
$CLIP save $SAVED || exit 2
LEFT=()   # what the cleanup could not put back, named in the exit 6 message
cleanup() {
  if $CLIP restore $SAVED 2>/dev/null; then rm -f $SAVED
  else LEFT+=("clipboard của người dùng (bản lưu: $SAVED)"); fi
  if [[ "$($INPUT_SOURCE current 2>/dev/null)" != "$ORIGINAL_SOURCE" ]]; then
    $INPUT_SOURCE select "$ORIGINAL_SOURCE" >/dev/null 2>&1 || LEFT+=("nguồn đầu vào (đang chọn khác $ORIGINAL_SOURCE)")
  fi
  if (( ${#LEFT} )); then
    log_error "Chưa dọn xong, còn sót: ${(j:; :)LEFT}"
    exit 6
  fi
}
trap cleanup EXIT
trap 'exit 130' INT
trap 'exit 143' TERM

front() { osascript -e 'tell application "System Events" to get name of first process whose frontmost is true'; }
# Keys as CGEvents, $2 ms apart (default 150); the key sender stops (status 3) when the front
# app changes while it types.
send() { # keys [delay-ms]
  "$KS" --keys "$1" --delay "${2:-150}" --jitter 0 --word-pause 0 >/dev/null \
    || { log_error "dừng giữa chừng: key-sender thoát mã $? khi gửi \"$1\""; exit 3; }
}
paste_text() { # text
  print -rn -- "$1" | pbcopy
  [[ "$(front)" == ghostty ]] || { log_error "Ghostty không ở trước, dừng"; exit 3; }
  send '{cmd+v}'
  sleep 0.4 # Fixed: Ghostty draws the pasted text with nothing to read from outside the terminal
}
cycle_to() { # id; stops the run when the source does not switch
  switch_to_source "$1" send
  case $? in
    0) ;;
    1) log_error "Phím tắt chuyển nguồn đang tắt hoặc không đọc được"; exit 4 ;;
    *) log_error "không chuyển được sang $1"; exit 4 ;;
  esac
  sleep 0.3 # Fixed: the input method is activated for Ghostty after the switch; nothing to read
}

osascript -e 'tell application "Ghostty" to activate'
sleep 1 # Fixed: Ghostty takes the front; checked on the next line
[[ "$(front)" == ghostty ]] || { log_error "Ghostty không ở trước, dừng"; exit 3; }
cycle_to $WANT
log_detail "nguồn: $($INPUT_SOURCE current)"
for keys in $KEYS_LINES; do
  paste_text " print -r -- \"$LABEL|"
  [[ "$(front)" == ghostty ]] || { log_error "Ghostty không ở trước, dừng"; exit 3; }
  send "$keys" 120
  sleep 0.5 # Fixed: time for the input method to handle the last key; nothing to read
  paste_text "\" >> '$OUT'"
  send '{return}'
  sleep 0.8 # Fixed: time for zsh to run the line before the next paste; the output file is
            # appended by zsh itself, so its size is not a sign that the prompt is back
done
LINES_WRITTEN=0
[[ -f $OUT ]] && LINES_WRITTEN=$(wc -l < $OUT | tr -d ' ')
(( LINES_WRITTEN > 0 )) || log_die 5 "Không có dòng nào vào $OUT: lệnh print của zsh không chạy (Ghostty không ở dấu nhắc rỗi?)"
if (( LINES_WRITTEN < ${#KEYS_LINES} )); then
  log_error "Chỉ $LINES_WRITTEN trên ${#KEYS_LINES} dòng vào $OUT"
  log_done "$LABEL: thiếu dòng"
  exit 5
fi
log_ok "$LABEL: $LINES_WRITTEN dòng trong $OUT"
log_done
