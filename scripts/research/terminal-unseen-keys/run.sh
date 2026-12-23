#!/bin/zsh
# Types the cells of docs/internal/research/UnseenEdits.md (section 1) in Terminal.app at a human pace, with Lynk Key and Apple's Vietnamese Telex as the control: keys a shell's line editor acts on, to learn which ones reach the input method.
# Side effects: builds, takes the screen, changes input source, changes user settings, kills processes
#
# Usage: scripts/research/terminal-unseen-keys/run.sh (--all | --cases ID,ID) [--runs N] [--dry-run]
#   --all        every cell, in table order
#   --cases A,B  ids or glob patterns from the table below, comma-separated; quote a pattern so the
#                shell does not expand it
#   --runs N     runs of each Lynk Key cell (default 1, at least 1); the Apple cells run once
#   --dry-run    print the cells that would run, type nothing (exit 0)
# A call with neither --all nor --cases prints the plan like --dry-run and exits 2: the run takes
# the screen and switches the input source.
#
# Each cell is one call of scripts/selftest/typing/run.sh (its safety rules apply). The
# Terminal window runs zsh with the settings in zshrc next to this script (no plugins, one
# history entry, a folder holding hanoi.txt for Tab, prompt "$ "), started with a leading
# space so a shell that ignores such lines keeps it out of the user's history. Needs the
# Debug input method for the perf log, which tells which keys reached it (a key Lynk Key sees
# leaves a line of its own: pass, reset…); Lynk Key and Apple's Telex must be enabled already
# (N4). The text, the perf/diag log and the full output of each cell go to
# build/terminal-unseen-keys/<time>/<cell>-<run>/, a table of all cells to summary.md there.
# Exit status: 0 when every cell gave the expected text; 1 when a cell gave other text; 5
# when a cell had no result; 2 a bad call, or the run stopped at a cell (the typing run's code 2:
# preparation failed); 3 the run stopped at a cell (a failed check before typing); 6 a cell left
# something it made (the typing run's code 6; the run stops; see that cell's typing.log). When
# there are several the order is 6, then 2 or 3, then 1, then 5.
# "expect" is correct Vietnamese typing (Telex, D20, D32) after what the shell did with the
# key, not the predicted result.
set -uo pipefail
ROOT="${0:A:h:h:h:h}"
source "$ROOT/scripts/lib/log.sh"
source "$ROOT/scripts/lib/args.sh"

APPLE_TELEX=com.apple.inputmethod.VietnameseIM.VietnameseTelex
TYPING="$ROOT/scripts/selftest/typing/run.sh"
DELAY=120
RUNS=1

# id | keys | expect
# Marks (typing/run.sh): ⌫ Delete, ← left arrow, → right arrow, ↑ up arrow, ⇥ Tab, ␗ ⌃W,
# ␕ ⌃U. What zsh does with each (emacs keymap): ⌫ deletes the letter before the caret;
# ⌃W the word before it ("a"); ⌃U the whole line; ← moves the caret one letter left; →
# at the end of the line changes nothing (zsh-autosuggestions would accept a suggestion
# there); ↑ puts the history entry "echo xin chào" in the line; ⇥ completes "ha" into
# "hanoi.txt ".
# - bksp: the cell of docs/internal/Compatibility.md 6.5. "ha", ⌫ → "h", then three times
#   a s → "há" and ⌫ → "h" (⌫ takes the last letter with its mark, D32): the line ends "h".
# - ctrlw: "chào a", ⌃W takes "a", then "anh": "chào anh".
# - ctrlu: "ba", ⌃U empties the line, then "anh".
# - left: "chao", ← before the o, f puts the huyền mark on the word before the caret
#   (D20) as in other apps: "chào".
# - right: "chào", →, then " anh".
# - up: "xin", ↑ replaces the line with "echo xin chào", then " nhé" (nhes).
# - tab: "cat ha", ⇥ completes the file name.
CELLS=(
  "bksp|ha⌫as⌫as⌫as⌫|h"
  "ctrlw|chaof a␗anh|chào anh"
  "ctrlu|ba␕anh|anh"
  "left|chao←f|chào"
  "right|chaof→ anh|chào anh"
  "up|xin↑ nhes|echo xin chào nhé"
  "tab|cat ha⇥|cat hanoi.txt "
)

WANT=() ALL=0 DRY_RUN=0
while (( $# )); do
  case "$1" in
    --runs) arg_int "$@"; RUNS=$2; shift 2 ;;
    --cases) arg_list WANT "$@"; shift 2 ;;
    --all) ALL=1; shift ;;
    --dry-run) DRY_RUN=1; shift ;;
    -h|--help) arg_help ;;
    *) arg_unknown "$1" ;;
  esac
done
(( ALL && ${#WANT} )) && arg_conflict --all --cases
(( RUNS >= 1 )) || arg_missing "--runs cần số nguyên dương"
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
  log_step "Ô sẽ gõ (${DELAY} ms giữa hai phím; ô của Lynk Key $RUNS lượt, ô của Apple 1 lượt):"
  for i in $ids; do wanted $i && log_detail $i; done
  (( DRY_RUN )) && { log_done "kế hoạch, không chạy gì"; exit 0; }
  arg_missing "Chưa chọn ô: thêm --all hoặc --cases ID,ID (hoặc --dry-run để chỉ xem kế hoạch)"
fi

OUT="$ROOT/build/terminal-unseen-keys/$(date +%Y%m%d-%H%M%S)"
ZDOT="$OUT/zdot"
mkdir -p "$ZDOT/files" || log_die 2 "Không tạo được $ZDOT"
cp "${0:A:h}/zshrc" "$ZDOT/.zshrc"
: > "$ZDOT/files/hanoi.txt"
SHELL_CMD=" exec env ZDOTDIR=${(q)ZDOT} zsh -i"
{
  print "| ô | bộ gõ | lượt | phím | mong đợi | được | mã thoát |"
  print "|---|---|---|---|---|---|---|"
} > "$OUT/summary.md"

PASS=0 WRONG=0 NO_RESULT=0 STOP=0
NO_RESULT_IDS=()
for cell in $CELLS; do
  parts=("${(@s:|:)cell}")
  id=$parts[1] keys=$parts[2] expect=$parts[3]
  wanted "$id" || continue
  for src in lynkkey apple; do
    runs=$RUNS; [[ $src == apple ]] && runs=1
    for (( r = 1; r <= runs; r++ )); do
      dir="$OUT/$id-$src-$r"; mkdir -p "$dir"
      args=(--delay "$DELAY" --keys "$keys" --expect "$expect" --out "$dir" --terminal-command "$SHELL_CMD")
      [[ $src == apple ]] && args+=(--source "$APPLE_TELEX")
      log_step "Ô $id, $src, lượt $r: phím \"$keys\""
      rc=0
      "$TYPING" $args --apps terminal > "$dir/typing.log" 2>&1 || rc=$?
      got="$(cat "$dir/terminal.txt" 2>/dev/null)"
      print -r -- "| $id | $src | $r | \`$keys\` | $expect | ${got:-—} | $rc |" >> "$OUT/summary.md"
      case $rc in
        0) PASS=$(( PASS + 1 )); log_ok "$id $src $r: \"$got\"" ;;
        1) WRONG=$(( WRONG + 1 )); log_error "$id $src $r: \"$got\" (mong đợi \"$expect\")" ;;
        2|3) tail -5 "$dir/typing.log" >&2
          NO_RESULT=$(( NO_RESULT + 1 )); NO_RESULT_IDS+=($id-$src-$r); STOP=$rc
          log_error "Dừng ở ô $id: không chạy được hoặc kiểm tra trước khi gõ không đạt (mã $rc)"; break 3 ;;
        6) tail -5 "$dir/typing.log" >&2
          NO_RESULT=$(( NO_RESULT + 1 )); NO_RESULT_IDS+=($id-$src-$r); STOP=6
          log_error "Dừng ở ô $id $src $r: lượt gõ để sót thứ nó tạo ra (mã 6; xem $dir/typing.log)"; break 3 ;;
        *) tail -5 "$dir/typing.log" >&2
          NO_RESULT=$(( NO_RESULT + 1 )); NO_RESULT_IDS+=($id-$src-$r)
          log_error "Ô $id $src $r không có kết quả (mã $rc), sang ô sau" ;;
      esac
    done
  done
done

cat "$OUT/summary.md"
log_detail "kết quả: $OUT"
log_facts "evidence: $OUT (mỗi ô một thư mục: chữ đọc lại, log perf, typing.log)" \
  "pass: $PASS" "wrong: $WRONG" "no_result: $NO_RESULT${NO_RESULT_IDS:+ (${(j: :)NO_RESULT_IDS})}"
if (( STOP )); then FAILED=$STOP
elif (( WRONG )); then FAILED=1
elif (( NO_RESULT )); then FAILED=5
else FAILED=0; fi
log_done "$PASS đạt, $WRONG sai, $NO_RESULT không có kết quả"
exit $FAILED
