#!/bin/zsh
# Checks "Thêm dấu cho từ đã gõ" (D20) in Google Docs (Chrome, Safari) and Word for the web (Chrome): a
# sentence that goes back over the space (⌫) to add a tone or a vowel mark to the word just
# typed, with a ⌫ inside an English word, typed at a human pace. Lynk Key three times per
# document, then the macOS Vietnamese Telex once as the control (same keys, same document).
# Side effects: builds, takes the screen, changes input source, changes user settings, changes online accounts
#
# Usage: scripts/selftest/typing/typed-word-docs.sh (--apps A,B | --all) [--runs N] [--dry-run]
#   --apps A,B      the documents to type into, comma-separated (once each), from:
#                     gdocs         Google Docs in Chrome
#                     gdocssafari   Google Docs in Safari
#                     wordweb       Word for the web in Chrome
#   --all           the three documents above. Not together with --apps.
#   --runs N        Lynk Key runs per document (default 3, at least 1)
#   --dry-run       check the call and print the plan; nothing is built, opened or typed
# Without --apps or --all the script prints the plan and exits 2, opening nothing.
#
# Each cell creates one new document in the account signed in in its browser (docs.new,
# word.new) and every run of the cell types into it;
# the document stays in that account (its link is printed at the end, to delete by hand). Each run goes through
# scripts/selftest/typing/run.sh (its safety rules apply, the document is left empty). Both
# input sources must be enabled already (N4). Text read back and the documents' links:
# build/typed-word-docs/<time>/ (git-ignored).
#
# Lynk Key must be set to Telex (the keys are Telex): another typing method stops the run before
# anything opens, exit 3.
#
# Exit status, run.sh's codes with the same meaning: 0 every Lynk Key cell gave the expected text; 1 a
# Lynk Key cell gave other text; 2 a bad call, or a cell did not run (preparation failed); 3, 4 a cell
# stopped (front/focus check or the typing method, input source); 6 a cell left something it
# made (a document's text is not emptied, a window is open); each of 2, 3, 4 and 6 ends the whole
# run; 5 a cell had no result (the text could not be read back), the run went on. When there are
# several the order is 6, then 2, 3, 4, then 5, then 1. The control (Apple Telex) is reported,
# and its wrong text does not change the status: Apple's Telex has no D20.
# The summary block counts the Lynk Key cells apart: pass, wrong, no_result.
set -uo pipefail
ROOT="${0:A:h:h:h:h}"
HERE="${0:A:h}"
source "$ROOT/scripts/lib/log.sh"
source "$ROOT/scripts/lib/args.sh"
source "$HERE/typing-common.sh"

APPLE_TELEX=com.apple.inputmethod.VietnameseIM.VietnameseTelex
# ⌫ over the space then o / j / es / ej: D20 on the word before; onlinr⌫e: ⌫ inside a word.
KEYS='Hom ⌫o nay minhf hoc ⌫j tieng ⌫es Viet ⌫ej voiws banj, buooir hojc onlinr⌫e raats vui. '
EXPECT='Hôm nay mình học tiếng Việt với bạn, buổi học online rất vui. '
# A human pace: words in one burst, a stop between words (run.sh, --word-pause).
PACE=(--delay 80 --jitter 30 --word-pause 250)
RUNS=3
ALL=0 DRY_RUN=0
typeset -a APPS
while (( $# )); do
  case $1 in
    --apps)    arg_list APPS "$@"; shift 2 ;;
    --all)     ALL=1; shift ;;
    --runs)    arg_int "$@"; RUNS=$2; shift 2 ;;
    --dry-run) DRY_RUN=1; shift ;;
    -h|--help) arg_help ;;
    gdocs|gdocssafari|wordweb) log_die 2 "Tên ô không còn là tham số vị trí: dùng --apps $1 (xem ${0:A} --help)" ;;
    *)         arg_unknown "$1" ;;
  esac
done
(( ALL && ${#APPS} )) && arg_conflict --all --apps
(( ALL )) && APPS=(gdocs gdocssafari wordweb)
for app in "${APPS[@]}"; do
  [[ $app == (gdocs|gdocssafari|wordweb) ]] || arg_missing "Ô không có trong $(basename $0): $app (chỉ gdocs, gdocssafari, wordweb)"
  same=(${(M)APPS:#$app}); (( ${#same} == 1 )) || arg_missing "Ô $app có hai lần trong --apps"
done
(( RUNS >= 1 )) || arg_missing "--runs phải là số nguyên dương"
if (( ! ${#APPS} )); then
  log_step "Chưa chọn ô: dùng --apps A,B hoặc --all"
  log_detail "mỗi ô tạo một tài liệu mới trong tài khoản đã đăng nhập trong trình duyệt (gdocs, gdocssafari, wordweb), gõ $RUNS lượt bằng Lynk Key rồi một lượt bằng Telex của Apple"
  log_die 2 "Không mở app, không gõ (xem ${0:A} --help)"
fi
if (( DRY_RUN )); then
  log_step "Chỉ kiểm lời gọi (--dry-run), không mở app, không gõ"
  log_detail "ô: ${APPS[*]}; mỗi ô $RUNS lượt Lynk Key và một lượt Telex của Apple"
  log_done "lời gọi hợp lệ"
  exit 0
fi
# The keys are Telex: under another typing method every Lynk Key cell would read as wrong text.
TYPING_METHOD="$(typing_method)"
if [[ "$TYPING_METHOD" != telex ]]; then
  log_error "Dừng: phím thử gõ theo Telex, mà Lynk Key đang đặt cách gõ $TYPING_METHOD; chưa mở app nào, không gõ."
  log_hint "Đổi về Telex trong cài đặt của Lynk Key rồi chạy lại."
  exit 3
fi

OUT="$ROOT/build/typed-word-docs/$(date +%Y%m%d-%H%M%S)"
mkdir -p "$OUT"
typeset -a SUMMARY
PASS=0 WRONG=0 NO_RESULT=0 STOP=0
cell() { # app run-label [run.sh options]
  local app="$1" label="$2"; shift 2
  local dir="$OUT/$app-$label" st
  log_step "$app · $label"
  "$HERE/run.sh" "${PACE[@]}" --keys "$KEYS" --expect "$EXPECT" --out "$dir" \
    --doc-file "$OUT/$app.url" "$@" --apps "$app"
  st=$?
  local verdict
  case $st in
    0) verdict=pass; SUMMARY+=("$app $label: đạt") ;;
    1) verdict=wrong; SUMMARY+=("$app $label: sai") ;;
    5) verdict=none; SUMMARY+=("$app $label: không có kết quả (mã 5)") ;;
    2) verdict=none; STOP=2; SUMMARY+=("$app $label: không chạy được (mã 2, lỗi chuẩn bị)") ;;
    3|4) verdict=none; STOP=$st; SUMMARY+=("$app $label: dừng (mã $st)") ;;
    6) verdict=none; STOP=6; SUMMARY+=("$app $label: chưa dọn xong thứ ô đã tạo (mã 6)") ;;
    *) verdict=none; STOP=$st; SUMMARY+=("$app $label: lỗi lạ (mã $st)") ;;
  esac
  # Apple's Telex has no "Thêm dấu cho từ đã gõ" (D20): its text is the control, not an
  # answer to score, so it stays out of the counts.
  if [[ $label != apple ]]; then
    case $verdict in
      pass) PASS=$(( PASS + 1 )) ;;
      wrong) WRONG=$(( WRONG + 1 )) ;;
      none) NO_RESULT=$(( NO_RESULT + 1 )) ;;
    esac
  fi
  return $st
}
LYNKKEY_WRONG=0 LYNKKEY_NO_RESULT=0
for app in "${APPS[@]}"; do
  for i in {1..$RUNS}; do
    cell "$app" "lynkkey-$i"
    case $? in
      0) ;;
      1) LYNKKEY_WRONG=1; log_error "$app lynkkey-$i: chữ khác chữ mong đợi" ;;
      5) LYNKKEY_NO_RESULT=1; log_error "$app lynkkey-$i: không có kết quả" ;;
      *) log_error "Dừng cả lượt sau ô $app lynkkey-$i."; break 2 ;;
    esac
  done
  cell "$app" apple --source "$APPLE_TELEX"
  case $? in
    0|1) ;;
    5) log_warn "$app apple: không có kết quả" ;;
    *) log_error "Dừng cả lượt sau ô $app apple."; break ;;
  esac
done
log_step "Tóm tắt"
print -rl -- "${SUMMARY[@]}"
for app in "${APPS[@]}"; do
  [[ -s "$OUT/$app.url" ]] && log_detail "tài liệu $app (xoá tay khi không cần): $(<"$OUT/$app.url")"
done
log_detail "chữ đọc lại: $OUT"
log_facts "evidence: $OUT (mỗi ô một thư mục <app>-<lượt>: chữ đọc lại, log perf, <app>.status)" \
  "pass: $PASS" "wrong: $WRONG" "no_result: $NO_RESULT"
if (( STOP )); then FAILED=$STOP
elif (( LYNKKEY_NO_RESULT )); then FAILED=5
elif (( LYNKKEY_WRONG )); then FAILED=1
else FAILED=0; fi
log_done "$PASS đạt, $WRONG sai, $NO_RESULT không có kết quả"
exit $FAILED
