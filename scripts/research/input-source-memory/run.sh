#!/bin/zsh
# Measures how macOS's per-document input source memory splits Chrome's web content: per tab, per window or one shared memory for all pages.
# Side effects: builds, takes the screen, changes input source
#
# Usage: scripts/research/input-source-memory/run.sh --yes [--runs N]
#        scripts/research/input-source-memory/run.sh --dry-run [--runs N]
#   --yes        run it: the run opens a Chrome window, switches the input source and types
#   --runs N     tab A / tab B round trips (default 3, at least 1)
#   --dry-run    print what the run would do, type nothing (exit 0)
# A call without --yes prints the plan like --dry-run and exits 2.
#
# Needs macOS's "Automatically switch to a document's input source" on
# (com.apple.HIToolbox AppleGlobalTextInputProperties TextInputGlobalPropertyPerContextInput),
# the "Select next source in Input menu" shortcut on, and U.S. and Lynk Key enabled.
# Opens one new Chrome window with two tabs of a local page (a text field that copies its
# text into the page title; Esc empties it), puts U.S. in tab A and Lynk Key in tab B with the
# system's shortcut, then switches tabs and reads which source macOS selects and which
# input method actually handles keys: "vieetj " gives "việt " with Lynk Key, "vieetj " with U.S. Then tab A
# loads another page in the same tab, and a new tab is opened from tab A; both are read too.
# Keys are only sent while Chrome is the front app. At the end the window is closed and the
# input source put back. The pages and the table go to build/input-source-memory/<time>/.
# Exit status: 0 every step was read; 2 a bad call or a precondition that is not met (the system
# option, a source not enabled, a tool that did not build); 3 Chrome was not in front, so no key
# was sent (stops the run); 4 the input source did not switch (stops the run); 5 a step could not
# be read (its row says "không đọc được"; the run goes on); 6 the Chrome window or the input
# source could not be put back (named; wins over every other code). Several at once: 6, then 3
# or 4, then 5.
set -uo pipefail
ROOT="${0:A:h:h:h:h}"
source "$ROOT/scripts/lib/log.sh"
source "$ROOT/scripts/lib/swift-tool.sh"
source "$ROOT/scripts/lib/args.sh"
source "$ROOT/scripts/lib/page-frame.sh"
source "$ROOT/scripts/lib/wait.sh"
source "$ROOT/scripts/lib/source-shortcut.sh"

ROUNDS=3 YES=0 DRY_RUN=0
while (( $# )); do
  case "$1" in
    --runs) arg_int "$@"; ROUNDS=$2; shift 2 ;;
    --yes) YES=1; shift ;;
    --dry-run) DRY_RUN=1; shift ;;
    -h|--help) arg_help ;;
    *) arg_unknown "$1" ;;
  esac
done
(( ROUNDS >= 1 )) || arg_missing "--runs cần số nguyên dương"
(( DRY_RUN && YES )) && arg_conflict --dry-run --yes
if (( DRY_RUN || ! YES )); then
  log_step "Đo bộ nhớ nguồn đầu vào theo ô nhập của Chrome: $ROUNDS vòng qua lại giữa hai tab"
  log_detail "mở một cửa sổ Chrome mới với hai tab trang cục bộ, đặt U.S. ở tab A và Lynk Key ở tab B bằng phím tắt chuyển nguồn, gõ \"vieetj \" để đọc bộ gõ nào xử lý"
  log_detail "chiếm màn hình; cuối lượt đóng cửa sổ và trả lại nguồn đầu vào"
  (( DRY_RUN )) && { log_done "kế hoạch, không chạy gì"; exit 0; }
  arg_missing "Chưa xác nhận: thêm --yes (hoặc --dry-run để chỉ xem kế hoạch)"
fi

US=com.apple.keylayout.US
LYNKKEY=com.waynedevvn.lynkkey.inputmethod.LynkKey.vi
INPUT_SOURCE="$(lynkkey_swift_tool input-source "$ROOT/scripts/lib/InputSource.swift")" || exit 2
KEY_SENDER="$(lynkkey_swift_tool key-sender "$ROOT/scripts/lib/KeySender.swift")" || exit 2
OUT="$ROOT/build/input-source-memory/$(date +%Y%m%d-%H%M%S)"
mkdir -p "$OUT"

per_context="$(defaults read com.apple.HIToolbox AppleGlobalTextInputProperties 2>/dev/null)"
[[ "$per_context" == *"TextInputGlobalPropertyPerContextInput = 1"* ]] \
  || log_die 2 "Tuỳ chọn tự chuyển nguồn theo tài liệu của macOS đang tắt: phép đo này không có nghĩa"
"$INPUT_SOURCE" enabled "" | grep -qx "$LYNKKEY" || log_die 2 "Lynk Key chưa có trong nguồn đầu vào"
"$INPUT_SOURCE" enabled "" | grep -qx "$US" || log_die 2 "U.S. chưa có trong nguồn đầu vào"
START_SOURCE="$("$INPUT_SOURCE" current)"

# The page: one text field with focus on load; its text goes to the title, which Chrome's
# AppleScript reads without "Allow JavaScript from Apple Events".
page() { # name
  {
    page_open "$1:" "Trang $1" "Nhớ nguồn đầu vào theo tab"
    print -r -- '<textarea id="t" class="field" autofocus spellcheck="false" autocomplete="off"></textarea>'
    cat <<EOF
<script>
const t = document.getElementById('t');
const show = () => document.title = '$1:' + t.value + '|';
t.addEventListener('input', show);
t.addEventListener('keydown', e => { if (e.key === 'Escape') { t.value = ''; show(); } });
</script>
EOF
  } > "$OUT/$1.html"
}
page tabA; page tabB; page tabA2; page tabC

chrome() { osascript -e "tell application \"Google Chrome\" to $1" 2>/dev/null; }
front_is_chrome() {
  [[ "$(osascript -e 'tell application "System Events" to name of first process whose frontmost is true')" == "Google Chrome" ]]
}
# Keys (KeySender.swift syntax) as CGEvents, $2 ms apart (default 150); the key sender checks
# again that the front app does not change while it types.
key() { # keys [delay-ms]
  front_is_chrome || { log_error "Chrome không ở trước: không gửi phím"; return 1; }
  "$KEY_SENDER" --keys "$1" --delay "${2:-150}" --jitter 0 --word-pause 0 >/dev/null \
    || { log_error "key-sender lỗi (mã $?) khi gửi \"$1\""; return 1; }
}
current() { "$INPUT_SOURCE" current; }

# With the system's shortcut (scripts/lib/source-shortcut.sh).
cycle_to() { # source-id; status 3: a key was not sent (Chrome not in front), 4: the source did not switch
  switch_to_source "$1" key
  case $? in
    0) return 0 ;;
    1) log_error "Phím tắt \"Select next source in Input menu\" đang tắt hoặc không đọc được"; return 4 ;;
    2) return 3 ;;
    *) log_error "Không chuyển được tới $1"; return 4 ;;
  esac
}

# Which input method handles keys in the focused field: types "vieetj " and reads the title.
# Prints "lynkkey", "us", other(<text seen>), or "không đọc được" with status 1 when the keys
# were not sent or the title is not the page's "<name>:<text>|" form (an error, no page).
probe() {
  local title text unreadable="không đọc được"
  # One key every 120 ms, close to normal typing (D13).
  key 'vieetj ' 120 || { print "$unreadable"; return 1; }
  sleep 0.6
  title="$(chrome 'title of active tab of front window')" && [[ "$title" == *:*'|' ]] \
    || { key '{esc}' >/dev/null; print "$unreadable"; return 1; }
  text="${${title#*:}%|}"
  key '{esc}' >/dev/null  # Esc empties the field
  sleep 0.3
  case "$text" in
    "việt ") print lynkkey ;;
    "vieetj ") print us ;;
    *) print "other($text)" ;;
  esac
}

short() { case "$1" in $US) print US ;; $LYNKKEY) print Lynk Key ;; *) print "$1" ;; esac; }

ERR=0
TABLE="$OUT/summary.md"
print "| Bước | Nguồn macOS báo | Phím ra |\n|---|---|---|" > "$TABLE"
row() { # step source probe
  print "| $1 | $2 | $3 |" >> "$TABLE"
  log_detail "$1: nguồn $2, phím ra $3"
}
read_step() { # step-name
  local src p
  sleep 1
  src="$(short "$(current)")"
  p="$(probe)" || ERR=1
  row "$1" "$src" "$p"
}

cleanup() {
  # A trap reset inside a zsh function is local to it, so the EXIT trap would run this again.
  (( ${CLEANED:-0} )) && return; CLEANED=1
  local left=()
  log_step "Dọn dẹp"
  if [[ -n "${WIN_ID:-}" ]]; then
    chrome "close (first window whose id is $WIN_ID)" >/dev/null || left+=("cửa sổ Chrome của phép đo (id $WIN_ID)")
  fi
  if [[ "$(current)" != "$START_SOURCE" ]]; then
    "$INPUT_SOURCE" select "$START_SOURCE" >/dev/null 2>&1 || true
  fi
  [[ "$(current)" == "$START_SOURCE" ]] || left+=("nguồn đầu vào (đang chọn $(short "$(current)"), lúc đầu $(short "$START_SOURCE"))")
  if (( ${#left} )); then
    log_error "Chưa dọn xong, còn sót: ${(j:; :)left}"
    exit 6
  fi
  log_ok "Đã đóng cửa sổ Chrome của phép đo, nguồn đầu vào: $(short "$(current)")"
}
trap cleanup EXIT
trap 'exit 130' INT
trap 'exit 143' TERM

log_step "Mở cửa sổ Chrome mới với hai tab"
chrome 'activate'
chrome 'make new window'
WIN_ID="$(chrome 'id of front window')"
chrome "set URL of active tab of front window to \"file://$OUT/tabA.html\""
chrome "make new tab at end of tabs of front window with properties {URL:\"file://$OUT/tabB.html\"}" >/dev/null
sleep 2

log_step "Đặt U.S. ở tab A, Lynk Key ở tab B"
chrome 'set active tab index of front window to 1'; sleep 1
cycle_to "$US" || exit $?
read_step "A, vừa đặt U.S."
chrome 'set active tab index of front window to 2'; sleep 1
read_step "B, lần đầu vào (chưa đặt)"
cycle_to "$LYNKKEY" || exit $?
read_step "B, vừa đặt Lynk Key"

log_step "Chuyển qua lại $ROUNDS vòng"
for r in {1..$ROUNDS}; do
  chrome 'set active tab index of front window to 1'
  read_step "vòng $r: về A"
  chrome 'set active tab index of front window to 2'
  read_step "vòng $r: về B"
done

log_step "Tab A mở trang khác trong cùng tab"
chrome 'set active tab index of front window to 1'; sleep 1
chrome "set URL of active tab of front window to \"file://$OUT/tabA2.html\""
sleep 2
read_step "A, sau khi mở trang khác"

log_step "Mở tab mới khi đang ở U.S. (tab A)"
chrome "make new tab at end of tabs of front window with properties {URL:\"file://$OUT/tabC.html\"}" >/dev/null
sleep 2
read_step "C, tab mới mở từ tab A"

log_ok "Bảng: $TABLE"
cat "$TABLE"
cleanup
(( ERR )) && log_warn "Có bước không đọc được (hàng \"không đọc được\" trong bảng): kết quả chưa đủ"
log_done
(( ERR )) && exit 5
exit 0
