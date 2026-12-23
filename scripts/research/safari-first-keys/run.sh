#!/bin/zsh
# Types the first keys into a freshly launched Safari, run after run, and records in what order the
# page received the text (docs/internal/research/LateAnswerFixes.md section 5.5).
# Side effects: builds, takes the screen, kills processes
#
# Usage: scripts/research/safari-first-keys/run.sh --yes [--runs N] [--keys KEYS --expect TEXT]
#        scripts/research/safari-first-keys/run.sh --dry-run [--runs N] [--keys KEYS --expect TEXT]
#   --yes          run it: every run quits and relaunches Safari and takes the screen
#   --runs N       runs (default 12, at least 1)
#   --keys KEYS    keys, sent as CGEvents 50 ms apart (default "Chieeuf nay anh "); needs --expect
#   --expect TEXT  the text they must give (default "Chiều nay anh "); needs --keys
#   --dry-run      print what the run would do, type nothing (exit 0)
# A call without --yes prints the plan like --dry-run and exits 2.
#
# Each run quits Safari the normal way (its windows close, Safari's own setting decides whether
# they come back), opens its event log page in a fresh Safari and types with the input source
# selected now: the script switches nothing, so select Lynk Key or Apple Telex with the system shortcut
# before. Keys are sent only when the page's title says its text area has the focus, and
# key-sender stops if Safari is no longer frontmost. When the focus is in Safari's address field,
# one Tab moves it to the text area, as in scripts/selftest/typing/run.sh. Safari stays open at
# the end with no tab of this run.
#
# The page writes into its title the text and the first events of the text area with the ms since
# it loaded: bi:<data> (beforeinput), in@<caret> (input), kd:<key>/<keyCode>, kp:<key> (keypress),
# sc:<caret> (selectionchange), F (focus). A title collapses runs of spaces and drops the last one,
# so the text is compared with --expect read the same way. Output in build/safari-first-keys/<time>/: <n>.txt (the
# title), <n>.sent (gaps between sent keys) and summary.tsv (run, ok|wrong|none, text). For the
# gap between the first two keys as the input method got them, run a Debug Lynk Key with
# `defaults write -g LynkKeyPerfLog -bool true` and read `log show` (ev_ns of the first two keys);
# delete the key afterwards.
#
# Exit status: 0 every run gave the expected text; 1 some run gave another text (summary.tsv names
# it); 5 no run gave another text but some run gave none (no focus, Safari did not quit); 2 a bad
# call or a tool that did not build. A run with no result is never counted as right or wrong.
set -uo pipefail
ROOT="${0:A:h:h:h:h}"
source "$ROOT/scripts/lib/log.sh"
source "$ROOT/scripts/lib/swift-tool.sh"
source "$ROOT/scripts/lib/wait.sh"
source "$ROOT/scripts/lib/args.sh"
source "$ROOT/scripts/lib/page-frame.sh"

RUNS=12 KEYS="Chieeuf nay anh " EXPECT="Chiều nay anh "
YES=0 DRY_RUN=0 keys_given=0 expect_given=0
while (( $# )); do
  case "$1" in
    --runs) arg_int "$@"; RUNS=$2; shift 2 ;;
    --keys) arg_value "$@"; KEYS=$2; keys_given=1; shift 2 ;;
    --expect) arg_value "$@"; EXPECT=$2; expect_given=1; shift 2 ;;
    --yes) YES=1; shift ;;
    --dry-run) DRY_RUN=1; shift ;;
    -h|--help) arg_help ;;
    *) arg_unknown "$1" ;;
  esac
done
(( RUNS >= 1 )) || arg_missing "--runs cần số nguyên dương"
(( keys_given == expect_given )) || arg_missing "--keys và --expect đi cùng nhau: chữ đáp án phải khớp chuỗi phím"
(( DRY_RUN && YES )) && arg_conflict --dry-run --yes
if (( DRY_RUN || ! YES )); then
  log_step "Gõ vào Safari vừa mở: $RUNS lượt, phím \"$KEYS\", mong đợi \"$EXPECT\""
  log_detail "mỗi lượt thoát Safari rồi mở lại trang ghi sự kiện, chiếm màn hình; nguồn đầu vào giữ như đang chọn"
  (( DRY_RUN )) && { log_done "kế hoạch, không chạy gì"; exit 0; }
  arg_missing "Chưa xác nhận: thêm --yes (hoặc --dry-run để chỉ xem kế hoạch)"
fi

KEY_SENDER="$(lynkkey_swift_tool key-sender "$ROOT/scripts/lib/KeySender.swift")" || exit 2
INPUT_SOURCE="$(lynkkey_swift_tool input-source "$ROOT/scripts/lib/InputSource.swift")" || exit 2
OUT="$ROOT/build/safari-first-keys/$(date +%Y%m%d-%H%M%S)"
mkdir -p "$OUT"
PAGE="$OUT/event-log-page.html"
{
  page_open "[none]" "Phím đầu trong Safari" "50 ms mỗi phím"
  print -r -- '<textarea id="t" class="field" autofocus spellcheck="false" autocomplete="off"></textarea>'
  page_close "$EXPECT"
  cat <<'HTML'
<script>
// The title carries everything the script reads back: "[t]" while the text area has the focus,
// its text, then the first events of the text area, each with ms since the page loaded.
const t = document.getElementById('t'), events = [], start = performance.now();
const add = s => { if (events.length < 60) events.push(s + '~' + Math.round(performance.now() - start)); show(); };
function show() { document.title = (document.activeElement === t ? '[t] ' : '[other] ') + t.value + ' | ' + events.join(' '); }
t.addEventListener('focus', () => add('F'));
t.addEventListener('keydown', e => add('kd:' + e.key + '/' + e.keyCode));
t.addEventListener('keypress', e => add('kp:' + e.key));
t.addEventListener('beforeinput', e => add('bi:' + (e.data ?? e.inputType)));
t.addEventListener('input', () => add('in@' + t.selectionStart));
document.addEventListener('selectionchange', () => { if (document.activeElement === t) add('sc:' + t.selectionStart); });
window.addEventListener('focus', show); window.addEventListener('blur', show);
show();
</script>
HTML
} > "$PAGE"
print -r -- $'run\tresult\ttext' > "$OUT/summary.tsv"

title() { osascript -e 'tell application "Safari" to name of current tab of front window' 2>/dev/null; }
safari_running() { pgrep -x Safari >/dev/null; }
safari_quit() { ! safari_running; }
title_is() { [[ "$(title)" == "$1"* ]]; }
page_shown() { [[ "$(title)" == "["* ]]; }
# A page title has its runs of white space collapsed and its ends trimmed: compare the same way.
as_title() { print -r -- "${(j: :)${(s: :)1}}"; }

log_step "Gõ vào Safari vừa mở, $RUNS lượt, nguồn đầu vào: $("$INPUT_SOURCE" current)"
pass=0 wrong=0 none=0
for (( i = 1; i <= RUNS; i++ )); do
  osascript -e 'tell application "Safari" to quit' >/dev/null 2>&1
  if ! wait_until 10 safari_quit; then
    log_warn "Lượt $i: Safari chưa thoát sau 10 giây, không gõ"
    print -r -- "$i"$'\tnone\t' >> "$OUT/summary.tsv"; (( none++ )); continue
  fi
  # Safari reports quitting before its process is gone; a launch right after can reach the old one.
  sleep 1
  open -a Safari "$PAGE"
  wait_until 10 page_shown
  if ! title_is "[t]"; then
    [[ "$(osascript -e 'tell application "System Events" to tell process "Safari"
      if frontmost is false then error "Safari is not frontmost"
      return description of (value of attribute "AXFocusedUIElement")
    end tell' 2>/dev/null)" == "smart search field" ]] \
      && "$KEY_SENDER" --keys '{tab}' --delay 150 --jitter 0 --word-pause 0 >/dev/null
    wait_until 5 title_is "[t]"
  fi
  if ! title_is "[t]"; then
    log_warn "Lượt $i: ô nhập của trang chưa có focus ($(title)), không gõ"
    print -r -- "$i"$'\tnone\t' >> "$OUT/summary.tsv"; (( none++ )); continue
  fi
  # As typing/run.sh after selecting the source: time for the input method to be activated.
  sleep 1.2
  "$KEY_SENDER" --keys "$KEYS" --delay 50 --jitter 0 --word-pause 0 --trace "$OUT/$i.sent" \
    || log_warn "Lượt $i: key-sender dừng (mã $?)"
  # Fixed, as typing/run.sh's default --settle: Safari applies the text asynchronously.
  sleep 0.8
  title > "$OUT/$i.txt"
  osascript -e 'tell application "Safari" to close current tab of front window' >/dev/null 2>&1
  text="$(<"$OUT/$i.txt")"; text="${text#\[t\] }"; text="${text%% | *}"
  if [[ "$text" == "$(as_title "$EXPECT")" ]]; then result=ok; (( pass++ )); else result=wrong; (( wrong++ )); fi
  print -r -- "$i"$'\t'"$result"$'\t'"$text" >> "$OUT/summary.tsv"
  log_detail "lượt $i: $result \"$text\""
done

log_detail "kết quả: $OUT"
log_facts "evidence: $OUT (<n>.txt: chữ và sự kiện của trang; summary.tsv)" \
  "pass: $pass" "wrong: $wrong" "no_result: $none"
log_done "$pass đạt, $wrong sai, $none không có kết quả"
if (( wrong )); then exit 1; fi
if (( none )); then exit 5; fi
