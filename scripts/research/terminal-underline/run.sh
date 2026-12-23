#!/bin/zsh
# Types the cells of docs/internal/research/GhosttyInput.md and TerminalAndUnderline.md (sections 2–3) in Sublime Text, Ghostty, xterm.js, Terminal.app, the terminal and editor of VS Code and text fields, with Lynk Key and Apple's Vietnamese Telex as the control.
# Side effects: builds, network, takes the screen, changes input source, changes user settings, kills processes
#
# Usage: scripts/research/terminal-underline/run.sh (--all | --cases ID,ID) [--delay MS] [--dry-run]
#   --all          every cell, in table order
#   --cases A,B    ids or glob patterns from the table below, comma-separated; quote a pattern so the
#                  shell does not expand it ('t4-*,t5-*', 't6-*')
#   --delay MS     pause between keys (default 120, close to normal typing; at least 1)
#   --dry-run      print the cells that would run, type nothing (exit 0)
# A call with neither --all nor --cases prints the plan like --dry-run and exits 2: the run takes
# the screen and switches the input source.
#
# Each cell is one call of scripts/selftest/typing/run.sh (its safety rules apply: keys
# only while the app's test window is in front; input source, clipboard and the Debug
# defaults keys put back at the end). Needs the Debug input method for underline and the
# perf log (scripts/dev/install-app.sh --debug); Lynk Key and Apple's Telex must be enabled
# already (N4). xterm cells load xterm.js from jsDelivr (network). The text of each cell,
# raw bytes or xterm.js data, pictures, the perf/diag log and the full output go to
# build/terminal-underline/<time>/<cell>/, a table of all cells to summary.md there.
# Exit status: 0 when every cell gave the expected text; 1 when a cell gave other text; 5
# when a cell had no result (the typing run's codes 4 and 5: the input source did not take, the
# text could not be read back; the run goes on); 2 a bad call, or the run stopped at a cell (the
# typing run's code 2: preparation failed); 3 the run stopped at a cell (a failed check before
# typing); 6 a cell left something it made (the typing run's code 6; the run stops; each leftover
# is in that cell's typing.log). When there are several the order is 6, then 2 or 3, then 1, then
# 5. A cell with no result is never counted as right or wrong.
# A cell run with underline whose underline-on was not reported is listed apart as
# underline_missing: its text was typed in place.
# "expect" is correct Vietnamese typing (Telex rules, D4, D20, D26, D32), not the
# predicted result.
set -uo pipefail
ROOT="${0:A:h:h:h:h}"
source "$ROOT/scripts/lib/log.sh"
source "$ROOT/scripts/lib/args.sh"

APPLE_TELEX=com.apple.inputmethod.VietnameseIM.VietnameseTelex
TYPING="$ROOT/scripts/selftest/typing/run.sh"
DELAY=120

# id | app | source (lynkkey, apple) | mode | keys | expect [| keys2 | expect2]
# Mode: words joined by "+": inplace; underline (--underline); shot (--shot: picture of
# the window right after the keys, before the last word is committed); busy (--busy
# 300:1000: the test page blocks its main thread 300 ms of every second); fast (30 ms
# between keys instead of --delay).
# Keys: ⌫ Delete, ← left arrow, ↩ Return (typing/run.sh).
# Cell groups (results: docs/internal/research/GhosttyInput.md and TerminalAndUnderline.md):
# - sub-*: Sublime Text holds the three edits of an already typed word: change the mark (D26), ⌫
#   back into a committed word then add a mark (D20), move left into a word then add a mark (D20).
# - gh-*: Ghostty cells start at an empty line, as right after Return; the underline cell ends with
#   Return.
# - t4-*: one line covering D32 (hoaf ⌫ f), D4 (windows), a word whose first replacement comes late
#   (nguwowif) and short ones, in terminals (Ghostty with zsh and vim, xterm.js) and text fields
#   (Chrome, also with a busy page; Safari; Sublime Text).
# - t5-*: in-place typing in Terminal.app (120 and 30 ms) and VS Code's integrated terminal
#   (xterm.js in Electron, also with a Return in the line); vsswitch types in the terminal, then
#   moves the focus to an empty editor of the same window and types there (the 7th and 8th fields:
#   keys and expected text of the editor); t5-vsterm-apple is the control of t5-vsterm with Apple's
#   Telex; t5-ghostty is the Ghostty cell with the same sentence (no ↩: Return ends its line). The
#   VS Code cells open a window and a terminal each: about 2 minutes; the others about 1.
# - t6-*: underline (D13) in VS Code, same keys as t5-vsterm and t5-vsswitch; --underline forces it
#   for the whole app, so the editor of t6-vsswitch-ul is underlined too.
# The t5/t6 sentence is Vietnamese with a meaning: "tôi dùng windows để hò hát với bạn", then, after
# a Return, "đường đẹp vui vẻ" (Telex, D4, D32: windows is restored; hoaf⌫f→hò: ⌫ takes the tone
# with the "à", then f). The editor line of t5-vsswitch: hoom→hôm, nay, dduwowngf→đường, ddepj→đẹp,
# vui, ver→vẻ.
# "expect" is the text the keys mean in Vietnamese, with ↩ shown as in the line of the cell
# (typing/run.sh). Fields that ignore the replacement range (D43) come out wrong in place; the cells
# measure what each app gives, the line being the verdict (what a zsh prompt shows) and the raw
# bytes what to read next to it.
CELLS=(
  "sub-lynkkey|sublime|lynkkey|inplace|tooisf ba ⌫j tooi←s|tồi bạ tối"
  "sub-lynkkey-ul|sublime|lynkkey|underline|tooisf ba ⌫j tooi←s|tồi bạ tối"
  "sub-apple|sublime|apple|inplace|tooisf ba ⌫j tooi←s|tồi bạ tối"
  "gh-lynkkey-dd|ghostty|lynkkey|inplace|dd|đ"
  "gh-lynkkey-toois|ghostty|lynkkey|inplace|toois|tối"
  "gh-lynkkey-vieetj|ghostty|lynkkey|inplace|vieetj|việt"
  "gh-lynkkey-ul-ret|ghostty|lynkkey|underline|toois vieetj↩|tối việt"
  "gh-apple-dd|ghostty|apple|inplace|dd|đ"
  "gh-apple-toois|ghostty|apple|inplace|toois|tối"
  "gh-apple-vieetj|ghostty|apple|inplace|vieetj|việt"
  "gh-apple-ret|ghostty|apple|inplace|toois vieetj↩|tối việt"
  "t4-gh|ghostty|lynkkey|inplace|toois vieetj ddi hocj nhaf nguwowif hoaf⌫f windows |tối việt đi học nhà người hò windows "
  "t4-ghv|ghosttyvim|lynkkey|inplace|toois vieetj ddi hocj nhaf nguwowif hoaf⌫f windows |tối việt đi học nhà người hò windows "
  "t4-gh-fast|ghostty|lynkkey|inplace+fast|toois vieetj ddi hocj nhaf nguwowif hoaf⌫f windows |tối việt đi học nhà người hò windows "
  "t4-xt|xterm|lynkkey|inplace|toois vieetj ddi hocj nhaf nguwowif hoaf⌫f windows |tối việt đi học nhà người hò windows "
  "t4-chrome|chrome|lynkkey|inplace|toois vieetj ddi hocj nhaf nguwowif hoaf⌫f windows |tối việt đi học nhà người hò windows "
  "t4-chrome-busy|chrome|lynkkey|inplace+busy|toois vieetj ddi hocj nhaf nguwowif hoaf⌫f windows |tối việt đi học nhà người hò windows "
  "t4-safari|safari|lynkkey|inplace|toois vieetj ddi hocj nhaf nguwowif hoaf⌫f windows |tối việt đi học nhà người hò windows "
  "t4-sublime|sublime|lynkkey|inplace|toois vieetj ddi hocj nhaf nguwowif hoaf⌫f windows |tối việt đi học nhà người hò windows "
  "t5-term120|terminal|lynkkey|inplace|tooi dungf windows ddeer hoaf⌫f hats vowis banj |tôi dùng windows để hò hát với bạn "
  "t5-term30|terminal|lynkkey|inplace+fast|tooi dungf windows ddeer hoaf⌫f hats vowis banj |tôi dùng windows để hò hát với bạn "
  "t5-ghostty|ghostty|lynkkey|inplace|tooi dungf windows ddeer hoaf⌫f hats vowis banj |tôi dùng windows để hò hát với bạn "
  "t5-vsterm|vscodeterm|lynkkey|inplace|tooi dungf windows ddeer hoaf⌫f hats vowis banj ↩dduwowngf ddepj vui ver |tôi dùng windows để hò hát với bạn ↩đường đẹp vui vẻ "
  "t5-vsswitch|vscodeswitch|lynkkey|inplace|tooi dungf windows ddeer hoaf⌫f hats vowis banj ↩|tôi dùng windows để hò hát với bạn ↩|hoom nay dduwowngf ddepj vui ver |hôm nay đường đẹp vui vẻ "
  "t5-vsterm-apple|vscodeterm|apple|inplace|tooi dungf windows ddeer hoaf⌫f hats vowis banj ↩dduwowngf ddepj vui ver |tôi dùng windows để hò hát với bạn ↩đường đẹp vui vẻ "
  "t6-vsterm-ul|vscodeterm|lynkkey|underline|tooi dungf windows ddeer hoaf⌫f hats vowis banj ↩dduwowngf ddepj vui ver |tôi dùng windows để hò hát với bạn ↩đường đẹp vui vẻ "
  "t6-vsswitch-ul|vscodeswitch|lynkkey|underline|tooi dungf windows ddeer hoaf⌫f hats vowis banj ↩|tôi dùng windows để hò hát với bạn ↩|hoom nay dduwowngf ddepj vui ver |hôm nay đường đẹp vui vẻ "
)

WANT=() ALL=0 DRY_RUN=0
while (( $# )); do
  case "$1" in
    --delay) arg_int "$@"; DELAY=$2; shift 2 ;;
    --cases) arg_list WANT "$@"; shift 2 ;;
    --all) ALL=1; shift ;;
    --dry-run) DRY_RUN=1; shift ;;
    -h|--help) arg_help ;;
    *) arg_unknown "$1" ;;
  esac
done
(( ALL && ${#WANT} )) && arg_conflict --all --cases
(( DELAY >= 1 )) || arg_missing "--delay phải từ 1 ms trở lên"
ids=(${CELLS%%|*})
wanted() { # id
  (( $#WANT == 0 )) && return 0
  local w
  for w in $WANT; do [[ $1 == ${~w} ]] && return 0; done
  return 1
}
for w in $WANT; do
  n=0
  for i in $ids; do [[ $i == ${~w} ]] && n=$(( n + 1 )); done
  (( n > 0 )) || arg_missing "Không có ô \"$w\" (--cases nhận id hoặc mẫu glob của bảng trên)"
done
if (( DRY_RUN || ! (ALL || ${#WANT}) )); then
  log_step "Ô sẽ gõ (${DELAY} ms giữa hai phím, xterm.js tải từ jsDelivr):"
  for i in $ids; do wanted $i && log_detail $i; done
  (( DRY_RUN )) && { log_done "kế hoạch, không chạy gì"; exit 0; }
  arg_missing "Chưa chọn ô: thêm --all hoặc --cases ID,ID (hoặc --dry-run để chỉ xem kế hoạch)"
fi

OUT="$ROOT/build/terminal-underline/$(date +%Y%m%d-%H%M%S)"
mkdir -p "$OUT"
{
  print "| ô | phím | mong đợi | được | byte gửi cho shell | phím 2 (soạn thảo) | mong đợi 2 | được 2 (␡ = U+007F) | mã thoát |"
  print "|---|---|---|---|---|---|---|---|---|"
} > "$OUT/summary.md"

PASS=0 WRONG=0 NO_RESULT=0 STOP=0
NO_RESULT_IDS=(); UNDERLINE_MISSING=()
for cell in $CELLS; do
  parts=("${(@s:|:)cell}")
  id=$parts[1] app=$parts[2] src=$parts[3] mode=$parts[4] keys=$parts[5] expect=$parts[6] keys2=${parts[7]:-} expect2=${parts[8]:-}
  wanted "$id" || continue
  dir="$OUT/$id"; mkdir -p "$dir"
  args=(--delay "$DELAY" --keys "$keys" --expect "$expect" --out "$dir")
  [[ -n $keys2 ]] && args+=(--keys2 "$keys2" --expect2 "$expect2")
  [[ $src == apple ]] && args+=(--source "$APPLE_TELEX")
  for m in ${(s:+:)mode}; do
    case $m in
      inplace) ;;
      underline) args+=(--underline) ;;
      shot) args+=(--shot) ;;
      busy) args+=(--busy 300:1000) ;;
      fast) args[2]=30 ;;
      *) log_die 2 "Ô $id: chế độ lạ \"$m\"" ;;
    esac
  done
  log_step "Ô $id: $app, $src, $mode, phím \"$keys\""
  rc=0
  "$TYPING" $args --apps "$app" > "$dir/typing.log" 2>&1 || rc=$?
  got="$(cat "$dir/$app.txt" 2>/dev/null)"
  raw=""
  if [[ -e "$dir/$app.raw" ]]; then
    # "byte Ghostty gửi xuống terminal: …" or "byte xterm.js gửi xuống terminal: …" (VS Code).
    raw="$(grep -oE 'byte [^ ]+ gửi xuống terminal: .*' "$dir/typing.log" | sed -E 's/^byte [^ ]+ gửi xuống terminal: //')"
  elif [[ -e "$dir/xterm.data" ]]; then
    raw="\"$(<"$dir/xterm.data")\""
  fi
  # vscodeswitch: the editor's text, U+007F as ␡.
  got2=""; k2col=""; [[ -n $keys2 ]] && k2col="\`$keys2\`"
  if [[ -e "$dir/$app.editor.txt" ]]; then
    got2="$(<"$dir/$app.editor.txt")"; got2="${got2//$'\x7f'/␡}"
  fi
  print -r -- "| $id | \`$keys\` | $expect | ${got:-—} | ${raw:-—} | ${k2col:-—} | ${expect2:-—} | ${got2:-—} | $rc |" >> "$OUT/summary.md"
  case $rc in
    0) PASS=$(( PASS + 1 )); log_ok "$id: \"$got\"" ;;
    1) WRONG=$(( WRONG + 1 )); log_error "$id: \"$got\" (mong đợi \"$expect\")" ;;
    2|3) tail -5 "$dir/typing.log" >&2
      NO_RESULT=$(( NO_RESULT + 1 )); NO_RESULT_IDS+=($id); STOP=$rc
      log_error "Dừng ở ô $id: không chạy được hoặc kiểm tra trước khi gõ không đạt (mã $rc, lý do ở dòng trên)"; break ;;
    6) tail -5 "$dir/typing.log" >&2
      NO_RESULT=$(( NO_RESULT + 1 )); NO_RESULT_IDS+=($id); STOP=6
      log_error "Dừng ở ô $id: lượt gõ để sót thứ nó tạo ra (mã 6; xem $dir/typing.log)"; break ;;
    *) tail -5 "$dir/typing.log" >&2
      NO_RESULT=$(( NO_RESULT + 1 )); NO_RESULT_IDS+=($id)
      log_error "Ô $id không có kết quả (mã $rc), sang ô sau" ;;
  esac
  grep -qx 'underline: missing' "$dir/$app.status" 2>/dev/null && UNDERLINE_MISSING+=($id)
  grep -h 'Không thấy' "$dir/typing.log" | sed "s/^/$id: /" >&2
done

cat "$OUT/summary.md"
log_detail "kết quả: $OUT"
log_facts "evidence: $OUT (mỗi ô một thư mục: chữ đọc lại, byte, log perf, <ô>.status, typing.log)" \
  "pass: $PASS" "wrong: $WRONG" "no_result: $NO_RESULT${NO_RESULT_IDS:+ (${(j: :)NO_RESULT_IDS})}" \
  ${UNDERLINE_MISSING:+"underline_missing: ${(j: :)UNDERLINE_MISSING}"}
if (( STOP )); then FAILED=$STOP
elif (( WRONG )); then FAILED=1
elif (( NO_RESULT )); then FAILED=5
else FAILED=0; fi
log_done "$PASS đạt, $WRONG sai, $NO_RESULT không có kết quả"
exit $FAILED
