#!/bin/zsh
# Types one text into real apps, idle and under load, to see whether in-place replacement goes wrong when the app is busy.
# Side effects: unless --dry-run, --print or a bare call: builds, takes the screen, changes input source, changes user settings
#
# Usage: scripts/selftest/load/run.sh (--all | --apps A,B) [--loads L,M] [--runs N] [--text std|edit] [--dry-run]
#        scripts/selftest/load/run.sh --print keys|expect [--text std|edit]
#   --all        the whole matrix: every app below
#   --apps A,B   only these apps of the matrix (safari chrome vscode terminal)
#   --loads L,M  only these loads (idle busy); busy still only in browsers
#   --runs N     repetitions of every condition (default 3)
#   --text T     std (default): TEXT_KEYS below, Telex in standard order; edit:
#                EDIT_KEYS, the same kind of sentences typed with free tone placement
#                (D28), a tone changed (vieetjs), a tone removed and put back (Chaofzf), ⌫ inside a
#                word (D32) and a tone added to a typed word (Hoc ⌫j, D20)
#   --dry-run    print the matrix and the estimated duration, run nothing (exit 0)
#   --print P    print the keys or the expected text of --text and exit 0: for runs this
#                script cannot do (Release build: no t_ns; another input source), e.g.
#                typing/run.sh --keys "$(load/run.sh --text edit --print keys)" …
#                It takes no other flag than --text
# A call with neither --all nor --apps prints the matrix like --dry-run and exits 2: the run takes
# the screen and changes the input source, so it only starts when told which apps.
#
# The question: at a human pace (--delay 100 --jitter 30), does a busy app make Lynk Key's
# in-place replacement (D11, D13) go wrong, and why. Three hypotheses, told apart by the
# per-key log of the Debug input method (scripts/perf/perf-report.sh):
#   H1  the busy app lets queued keys go in a burst: keys reach the input method < 10 ms
#       apart (gap_a/gap_b) although they were sent evenly (evgap_d), lag_us is large,
#       and the < 10 ms failure follows (docs/internal/Compatibility.md 6.2).
#   H2  keys arrive evenly (gap_d) but the app has not applied the previous insertText
#       yet, so selectedRange is stale: mismatch/resync at gaps ≥ 10 ms (gap_ge10_*),
#       or wrong text with even gaps.
#   H3  neither: the text is right and there are no mismatches.
#
# Matrix, each cell one call of scripts/selftest/typing/run.sh (its safety rules apply):
#   apps   safari chrome vscode terminal
#   load   idle; busy (--busy 300:1000: the test page blocks its main thread 300 ms of every second;
#          browsers only)
#   mode   inplace; underline (--underline, D13)
#   rep    1..N
# = (2 browsers × 2 loads + 2 apps × 1 load) × 2 modes × N = 36 cells for N = 3. The loop runs app,
# then rep, then load, then mode: each app is done before the next one (scripts/CLAUDE.md), and
# within an app slow drift (heat, other work on the Mac) spreads over the loads and modes compared
# instead of landing on one.
#
# Text: a fixed Telex string (TEXT_KEYS below) and the text the engine gives for it (TEXT_EXPECT):
# four sentences of modern Vietnamese with English words that must be restored (Deadline, project,
# email, meeting, Netflix, YouTube; D4) and the word ends Space , . ? (D4). Not built from
# scripts/research/compare-ims/*.txt: those are 100+ sentences, too long to type 60 times, and
# their scoring accepts both tone placements while typing/run.sh compares exactly. Words that are
# also valid Vietnamese ("reset" → "rết", "password" → "pasword" by D26) are left out, so a wrong
# text means the replacement went wrong. macOS autocorrect may still change a word after Lynk Key typed
# it right (D4, known limit): the idle cells are the control.
#
# Needs: the Debug input method built from a commit that logs t_ns (LynkKeyPerfLog lines; a
# Release build or an older Debug build logs no arrival times, and the run stops after
# the first cell), the Lynk Key input source enabled, the four apps installed, the
# Accessibility permission for the terminal running it. Takes the screen for the whole
# run; the estimate is printed before the first cell.
#
# Output in build/load/<time>/: per cell <app>-<load>-<mode>-<rep>/ with the text read back
# (<app>.txt), the raw perf log lines (<app>.perf.log, numbers and bundle IDs only, D8),
# perf-report output (perf.txt) and typing/run.sh's own output (typing.log); and summary.tsv, one
# row per cell:
#   app load mode rep text_ok mismatch resync gap_lt2 gap_2_10 gap_10_20 gap_ge20
#   bad_lt10 bad_ge10 evgap_lt10 lag_p50_us lag_p99_us
# (bad_* = mismatch + resync keys by their arrival gap; evgap_lt10 = keys sent < 10 ms after the
# previous one; "-" = not in the log.) text_ok is 1 (the text is the expected one), 0 (read back,
# other text), none (no result: the text could not be read back, or the cell stopped; the metrics
# are "-") or invalid (a mode=underline cell where the input method did not report underline-on,
# so the cell typed in place: not an underline measurement). Cells with none or invalid are never
# counted as right or wrong; the summary block counts pass, wrong, no_result and invalid apart. The
# summary is printed at the end, also after ⌃C (cells done so far).
#
# Cleanup: each typing/run.sh call cleans up after itself, also on ⌃C. As a second line this script
# saves at start and puts back at exit the selected input source, the clipboard and LynkKeyPerfLog, so
# a call that died without its cleanup cannot make the next call take a test value for the user's.
# It refuses to start while LynkKeyDebugForceUnderline is set (typing/run.sh --underline deletes it at
# exit).
#
# Exit status, one meaning per code as in typing/run.sh: 0 every cell has the expected text; 1 some
# cell has another text (read back; the summary names it); 2 a bad call, a preparation that failed
# (an input source or tool that did not build, LynkKeyDebugForceUnderline set) or the typing run's own 2
# (input method not installed, screen locked, …), which stops the matrix; 3/4 as the typing run
# (3: failed front/focus/window check; 4: input source), which stops the matrix; 5 the matrix ran,
# no cell has another text, but some cell has no result (its row says none); 6 something the run
# or a typing call made is still there after the cleanup (each named; wins over every other code);
# 130 on ⌃C. Several at once: 6, then a code that stopped the matrix, then 1, then 5. A matrix
# whose input method logs no key times stops at the first cell (2) with the reason the typing run
# found.
set -uo pipefail

SELF="${0:A}"
ROOT="${SELF:h:h:h:h}"
source "$ROOT/scripts/lib/log.sh"
source "$ROOT/scripts/lib/swift-tool.sh"
source "$ROOT/scripts/lib/defaults-key.sh"
source "$ROOT/scripts/selftest/load/perf-values.sh"
TYPING="$ROOT/scripts/selftest/typing/run.sh"
REPORT="$ROOT/scripts/perf/perf-report.sh"

source "$ROOT/scripts/lib/args.sh"

REPS=3
DRY_RUN=0
ALL=0
ONLY_APPS=()
ONLY_LOADS=()
TEXT=std
PRINT=""
while (( $# )); do
  case "$1" in
    --runs) arg_int "$@"; REPS=$2; shift 2 ;;
    --all) ALL=1; shift ;;
    --apps) arg_list ONLY_APPS "$@"; shift 2 ;;
    --loads) arg_list ONLY_LOADS "$@"; shift 2 ;;
    --text) arg_value "$@"; TEXT=$2; shift 2 ;;
    --print) arg_value "$@"; PRINT=$2; shift 2 ;;
    --dry-run) DRY_RUN=1; shift ;;
    -h|--help) arg_help ;;
    *) arg_unknown "$1" ;;
  esac
done
(( REPS >= 1 )) || arg_missing "--runs cần số nguyên dương"
(( ALL && ${#ONLY_APPS} )) && arg_conflict --all --apps
if [[ -n $PRINT ]]; then
  (( DRY_RUN )) && arg_conflict --print --dry-run
  (( ALL )) && arg_conflict --print --all
  (( ${#ONLY_APPS} )) && arg_conflict --print --apps
  (( ${#ONLY_LOADS} )) && arg_conflict --print --loads
fi

DELAY_MS=100
JITTER_MS=30
BUSY=300:1000
# Checked with LynkKeyEngine (default options, D15): these keys give exactly TEXT_EXPECT.
TEXT_KEYS='Chieeuf nay anh cos ranhr khoong, minhf ddi uoongs caf phee nhes. Deadline cuar project nayf laf thuws saus tuaanf sau. Seeps vuwaf guwir email veef buooir meeting toois qua. Toois nay xem phim treen Netflix hay YouTube ddaay? '
TEXT_EXPECT='Chiều nay anh có rảnh không, mình đi uống cà phê nhé. Deadline của project này là thứ sáu tuần sau. Sếp vừa gửi email về buổi meeting tối qua. Tối nay xem phim trên Netflix hay YouTube đây? '
# --text edit: checked with LynkKeyEngine the same way (ExternalCasesTests's
# replay, which also plays ⌫ and D20): these keys give exactly EDIT_EXPECT. Chaofzf puts a
# tone, removes it (z) and puts it back: "Chào".
EDIT_KEYS='Sasng nay mojot nguoiwf banj guiwr email hoir veef deadline cuar project. Minhf phari vieetjs laji kees hoajch truwocs meeting chieeuf nay. Hoc ⌫j tieesng Anh khoong⌫g khos, chir caanf dduwowjc luyeenj ddeeuf mooix ngayf. Chaofzf banj, xem video treen YouTube huowsng daanx nhes. '
EDIT_EXPECT='Sáng nay một người bạn gửi email hỏi về deadline của project. Mình phải viết lại kế hoạch trước meeting chiều nay. Học tiếng Anh không khó, chỉ cần được luyện đều mỗi ngày. Chào bạn, xem video trên YouTube hướng dẫn nhé. '
case $TEXT in
  std) ;;
  edit) TEXT_KEYS=$EDIT_KEYS; TEXT_EXPECT=$EDIT_EXPECT ;;
  *) arg_missing "--text phải là std hoặc edit" ;;
esac
case $PRINT in
  "") ;;
  keys) print -rn -- "$TEXT_KEYS"; exit 0 ;;
  expect) print -rn -- "$TEXT_EXPECT"; exit 0 ;;
  *) arg_missing "--print phải là keys hoặc expect" ;;
esac

APPS=(safari chrome vscode terminal)
if (( ${#ONLY_APPS} )); then
  uniq=(${(u)ONLY_APPS})
  (( ${#ONLY_APPS} == ${#uniq} )) || arg_missing "--apps có app lặp lại: ${(j:,:)ONLY_APPS}"
  for a in $ONLY_APPS; do (( ${APPS[(Ie)$a]} )) || arg_missing "--apps: app không có trong ma trận: $a (có: ${(j:, :)APPS})"; done
  APPS=($ONLY_APPS)
fi
if (( ${#ONLY_LOADS} )); then
  uniq=(${(u)ONLY_LOADS})
  (( ${#ONLY_LOADS} == ${#uniq} )) || arg_missing "--loads có tải lặp lại: ${(j:,:)ONLY_LOADS}"
  for l in $ONLY_LOADS; do [[ $l == (idle|busy) ]] || arg_missing "--loads: tải không có trong ma trận: $l (có: idle, busy)"; done
fi
MODES=(inplace underline)
loads_for() { # app → its load conditions
  case "$1" in
    safari|chrome) print -r -- "idle busy" ;;
    *) print -r -- "idle" ;;
  esac
}
CELLS=()
for app in $APPS; do
  for rep in {1..$REPS}; do
    for load in ${=$(loads_for $app)}; do
      (( ${#ONLY_LOADS} )) && (( ! ${ONLY_LOADS[(Ie)$load]} )) && continue
      for mode in $MODES; do CELLS+=("$app $load $mode $rep"); done
    done
  done
done

# Estimate: each key costs the pause plus up to ~15 ms of sending and handling; each cell
# ~12 s more (start the script, open the app or page, select Lynk Key, read the text back,
# close, read the log).
KEY_COUNT=${#TEXT_KEYS}   # ASCII keys: characters = bytes, whatever the locale
CELL_S=$(( KEY_COUNT * (DELAY_MS + 15) / 1000 + 12 ))
TOTAL_S=$(( ${#CELLS} * CELL_S ))
log_step "Ma trận tải: ${#CELLS} ô (${(j: :)APPS} × ${${(j:/:)ONLY_LOADS}:-idle/busy} × ${(j:/:)MODES} × $REPS lần; busy chỉ ở trình duyệt)"
log_detail "mỗi ô $KEY_COUNT phím, nghỉ ${DELAY_MS} ± ${JITTER_MS} ms giữa hai phím"
log_detail "ước tính: khoảng $(log_duration $CELL_S) mỗi ô, tổng khoảng $(log_duration $TOTAL_S)"
(( ${#CELLS} )) || arg_missing "Không có ô nào: ${(j:, :)APPS} không có tải ${(j:, :)ONLY_LOADS}"
if (( DRY_RUN || ! (ALL || ${#ONLY_APPS}) )); then
  for c in $CELLS; do log_detail "$c"; done
  (( DRY_RUN )) && { log_done "kế hoạch, không chạy gì"; exit 0; }
  log_hint "Chạy này chiếm màn hình và đổi nguồn đầu vào, nên chưa chạy gì."
  arg_missing "Chưa chọn app: thêm --all hoặc --apps A,B (hoặc --dry-run để chỉ xem kế hoạch)"
fi

PERF_KEY=LynkKeyPerfLog
FORCE_KEY=LynkKeyDebugForceUnderline
if defaults read -g "$FORCE_KEY" >/dev/null 2>&1; then
  log_error "$FORCE_KEY đang được đặt; typing/run.sh --underline sẽ xoá nó khi xong."
  log_hint "Xoá trước nếu không cần (defaults delete -g $FORCE_KEY) rồi chạy lại."
  exit 2
fi

INPUT_SOURCE="$(lynkkey_swift_tool input-source "$ROOT/scripts/lib/InputSource.swift")" || exit 2
CLIPBOARD="$(lynkkey_swift_tool clipboard "$ROOT/scripts/lib/Clipboard.swift")" || exit 2

OUT="$ROOT/build/load/$(date +%Y%m%d-%H%M%S)"
mkdir -p "$OUT"
SUMMARY="$OUT/summary.tsv"
print -r -- $'app\tload\tmode\trep\ttext_ok\tmismatch\tresync\tgap_lt2\tgap_2_10\tgap_10_20\tgap_ge20\tbad_lt10\tbad_ge10\tevgap_lt10\tlag_p50_us\tlag_p99_us' > "$SUMMARY"

# Second line of cleanup (see the header): what was there before the first call.
ORIGINAL_SOURCE="$("$INPUT_SOURCE" current)"
WORK="$(mktemp -d)"
"$CLIPBOARD" save "$WORK/clipboard.plist" || exit 2
# A type it cannot put back: typing/run.sh refuses to start, so the key stays as it is.
defaults_save -g "$PERF_KEY" || true
LEFT=()   # what the cleanup could not put back, named in the exit 6 message
SUMMARY_PRINTED=0
print_summary() { # once: at the end of the run, or in cleanup after ⌃C or a stop
  (( SUMMARY_PRINTED )) && return 0
  SUMMARY_PRINTED=1
  [[ -s "$SUMMARY" ]] || return 0
  log_step "Tóm tắt ($SUMMARY)"
  column -t -s $'\t' "$SUMMARY"
  log_detail "kết quả: $OUT"
}
cleanup() {
  defaults_restore -g "$PERF_KEY" || LEFT+=("khoá defaults $PERF_KEY")
  defaults delete -g "$FORCE_KEY" >/dev/null 2>&1
  defaults read -g "$FORCE_KEY" >/dev/null 2>&1 && LEFT+=("khoá defaults $FORCE_KEY")
  "$CLIPBOARD" restore "$WORK/clipboard.plist" 2>/dev/null || LEFT+=("clipboard của người dùng")
  rm -rf "$WORK"
  if [[ "$("$INPUT_SOURCE" current 2>/dev/null)" != "$ORIGINAL_SOURCE" ]]; then
    "$INPUT_SOURCE" select "$ORIGINAL_SOURCE" >/dev/null 2>&1 || LEFT+=("nguồn đầu vào (đang chọn khác $ORIGINAL_SOURCE)")
  fi
  print_summary
  if (( ${#LEFT} )); then
    log_error "Chưa dọn xong, còn sót: ${(j:; :)LEFT}"
    exit 6
  fi
}
trap cleanup EXIT
trap 'exit 130' INT
trap 'exit 143' TERM

STATUS=0
index=0
PASS=0; WRONG=0; NO_RESULT=0; INVALID=0
for cell in $CELLS; do
  (( index += 1 ))
  parts=(${=cell}); app=$parts[1]; load=$parts[2]; mode=$parts[3]; rep=$parts[4]
  dir="$OUT/$app-$load-$mode-$rep"
  mkdir -p "$dir"
  args=(--delay $DELAY_MS --jitter $JITTER_MS --keys "$TEXT_KEYS" --expect "$TEXT_EXPECT" --out "$dir")
  case $load in
    busy) args+=(--busy $BUSY) ;;
  esac
  [[ $mode == underline ]] && args+=(--underline)
  log_step "Ô $index/${#CELLS}: $app, tải $load, $mode, lần $rep"
  rc=0
  "$TYPING" $args --apps $app > "$dir/typing.log" 2>&1 || rc=$?
  status_file="$dir/$app.status"
  cell_state="$(head -1 "$status_file" 2>/dev/null)"
  # 0 and 1 are results (the text differs from the expected one); 5 is a cell with no result
  # and the matrix goes on; anything else stops it (2: not prepared, 3, 4: stopped, 6: the call
  # left something it made).
  if (( rc == 6 )); then
    tail -5 "$dir/typing.log" >&2
    log_error "Ô $index để sót thứ nó tạo ra (mã thoát 6); nhật ký: $dir/typing.log"
    NO_RESULT=$(( NO_RESULT + 1 ))
    STATUS=6
    break
  fi
  if (( rc == 5 )) || [[ $cell_state == none ]]; then
    NO_RESULT=$(( NO_RESULT + 1 ))
    log_error "Ô $index không có kết quả: không đọc được chữ (mã thoát $rc); nhật ký: $dir/typing.log"
    row=($app $load $mode $rep none - - - - - - - - - - -)
    print -r -- "${(pj:\t:)row}" >> "$SUMMARY"
    STATUS=5
    sleep 1
    continue
  fi
  if (( rc > 1 )) || [[ -z $cell_state ]]; then
    tail -5 "$dir/typing.log" >&2
    log_error "Ô $index dừng (mã thoát $rc); nhật ký: $dir/typing.log"
    NO_RESULT=$(( NO_RESULT + 1 ))
    (( rc > 1 )) && STATUS=$rc || STATUS=2
    break
  fi
  # --app matches part of the bundle ID, any case: safari, chrome, vscode, terminal.
  "$REPORT" --input "$dir/$app.perf.log" --app $app > "$dir/perf.txt" 2>&1
  p="$dir/perf.txt"
  if [[ "$(metric "$p" gap_d_ge20ms)" == - ]]; then
    log_error "Ô $index không có thời điểm phím (t_ns) trong nhật ký: $(grep '^timing: ' "$status_file" | sed 's/^timing: //')."
    log_hint "Nhật ký của ô: $dir/$app.perf.log; số đo: $p. Bản Debug mới: scripts/dev/install-app.sh --debug, rồi chạy lại."
    STATUS=2
    break
  fi
  ok=$(( rc == 0 ))
  text_ok=$ok
  if [[ $mode == underline ]] && grep -qx 'underline: missing' "$status_file"; then
    text_ok=invalid; INVALID=$(( INVALID + 1 ))
    log_warn "Ô $index: bộ gõ không báo underline-on, ô này gõ tại chỗ: không phải ô đo chế độ gạch chân (text_ok = invalid)"
  fi
  row=(
    $app $load $mode $rep $text_ok
    "$(metric "$p" count_mismatch)"
    "$(sum "$(metric "$p" count_resync)" "$(metric "$p" count_resync_pass)")"
    "$(metric "$p" gap_a_lt2ms)" "$(metric "$p" gap_b_2to10ms)"
    "$(metric "$p" gap_c_10to20ms)" "$(metric "$p" gap_d_ge20ms)"
    "$(sum "$(metric "$p" gap_lt10_mismatch)" "$(metric "$p" gap_lt10_resync)")"
    "$(sum "$(metric "$p" gap_ge10_mismatch)" "$(metric "$p" gap_ge10_resync)")"
    "$(sum "$(metric "$p" evgap_a_lt2ms)" "$(metric "$p" evgap_b_2to10ms)")"
    "$(metric "$p" lag_us p50)" "$(metric "$p" lag_us p99)"
  )
  print -r -- "${(pj:\t:)row}" >> "$SUMMARY"
  if (( ok )); then PASS=$(( PASS + 1 )); log_ok "đúng chữ"; else WRONG=$(( WRONG + 1 )); log_error "sai chữ (xem $dir/$app.txt)"; fi
  # Fixed: typing/run.sh reads the log from a start time in whole seconds; one second
  # between cells keeps this cell's lines out of the next cell's log.
  sleep 1
done

print_summary
# Wrong texts are the verdict: 1 unless the run stopped (a stop code stays) or only lacks results.
(( WRONG && (STATUS == 0 || STATUS == 5) )) && STATUS=1
log_facts "evidence: $OUT (mỗi ô một thư mục: chữ đọc lại, log perf, perf.txt, <app>.status, typing.log; summary.tsv)" \
  "pass: $PASS" "wrong: $WRONG" "no_result: $NO_RESULT" "invalid_underline: $INVALID"
if (( STATUS == 0 )); then log_done "$PASS đạt, $WRONG sai, $NO_RESULT không có kết quả"
elif (( STATUS == 1 )); then log_error "Có ô sai chữ: $PASS đạt, $WRONG sai, $NO_RESULT không có kết quả"; log_done "mã thoát 1"
else log_error "Ma trận chưa đủ kết quả (mã thoát $STATUS): $PASS đạt, $WRONG sai, $NO_RESULT không có kết quả"; log_done "mã thoát $STATUS"; fi
exit $STATUS
